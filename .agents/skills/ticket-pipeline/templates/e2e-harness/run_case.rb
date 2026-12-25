require "json"
require "net/http"

TAG = "e2e7337"
S = __dir__
CALLS = "#{S}/calls.log"
CASE = ENV.fetch("CASE")
TARGET = ENV.fetch("TARGET", "t4g.large")
FAKE = "http://127.0.0.1:31337"

def log_calls(entry)
  File.open(CALLS, "a") { |f| f.puts(JSON.generate({ "ts" => Time.now.utc.iso8601 }.merge(entry))) }
end

def fake_control(payload)
  uri = URI("#{FAKE}/__control")
  res = Net::HTTP.post(uri, JSON.generate(payload), { "Content-Type" => "application/json" })
  log_calls("kind" => "fake_control", "payload" => payload, "response" => res.body)
  res.body
end

class E2E7337Stop < Exception; end

module E2E7337Harness
  def run_copy_step
    raise E2E7337Stop, "e2e7337 stop after add_members"
  end
end
Clickhouse::TemporaryHaResize::ResizeRunJob.prepend(E2E7337Harness)

module E2E7337KeeperNoop
  def add!(**kwargs)
    { "e2e7337" => "keeper add stubbed" }
  end
end
Clickhouse::TemporaryHaResize::KeeperMembershipChange.prepend(E2E7337KeeperNoop)

class << OpsAlertService
  alias_method :e2e7337_orig_temporary_ha_resize_refused, :temporary_ha_resize_refused
  def temporary_ha_resize_refused(run, reason: nil, codes: nil)
    result = e2e7337_orig_temporary_ha_resize_refused(run, reason: reason, codes: codes)
    log_calls(
      "kind" => "ops_alert_call", "run_pid" => run&.pid, "reason" => reason, "codes" => codes,
      "returned" => result.inspect, "slack_env_set" => ENV["SLACK_OPS_ALERTS_WEBHOOK_URL"].present?
    )
    result
  end
end

org = Organization.find_by!(pid: "org_#{TAG}_1")
instance = CloudInstance.find_by!(pid: "ci_#{TAG}_1")
endpoint = WebhookEndpoint.find_by!(pid: "whe_#{TAG}_1")

def build_run(org:, instance:, case_name:, target:)
  policy = ScalingPolicy.find_or_create_by!(
    cloud_instance_pid: instance.pid, organization_pid: org.pid,
    scaling_action: "manual_scale", metric_name: "manual_trigger", enabled: true
  ) do |p|
    p.target_instance_type = target
    p.details = { "target_instance_type" => target }
  end
  policy.update!(target_instance_type: target, details: { "target_instance_type" => target, "e2e7337_case" => case_name })
  event = ScalingEvent.create!(
    cloud_instance: instance, scaling_policy: policy, event_type: "manual_scale",
    status: "pending", triggered_at: Time.current,
    details: { "previous_status" => "running", "fanout" => false, "target_instance_type" => target, "e2e7337_case" => case_name }
  )
  run = ClickhouseResizeRun.create!(
    organization_pid: org.pid, cloud_instance_pid: instance.pid,
    group_id: instance.group_id, scaling_event_id: event.id, mode: "manual",
    target_instance_type: target, status: "pending", touched_at: Time.current
  )
  steps = []
  %w[check prepare].each do |name|
    steps << { "name" => name, "status" => "completed", "started_at" => Time.current.iso8601,
               "finished_at" => Time.current.iso8601 }
  end
  run.update_columns(steps: steps)
  run
end


def reset_e2e_state!(instance, org)
  ClickhouseResizeRun.where(cloud_instance_pid: instance.pid).delete_all
  ScalingEvent.where(cloud_instance_pid: instance.pid).delete_all
  extra_pids = CloudInstance.where(master_id: instance.pid).pluck(:pid)
  InstanceNetwork.where(cloud_instance_pid: extra_pids).delete_all if extra_pids.any?
  CloudInstance.where(master_id: instance.pid).delete_all
  extra_agents = Agent.where(organization_pid: org.pid).where.not(pid: "agent_#{TAG}_1").pluck(:pid)
  if extra_agents.any?
    AgentToken.where(agent_pid: extra_agents).delete_all
    Agent.where(pid: extra_agents).delete_all
  end
  WebhookEvent.where(webhook_endpoint_pid: "whe_#{TAG}_1").delete_all
end

reset_e2e_state!(instance, org) if %w[a b].include?(CASE)
before_event_pids = WebhookEvent.where(webhook_endpoint_pid: endpoint.pid).pluck(:pid)

run =
  case CASE
  when "a"
    fake_control({ "reset" => true })
    build_run(org: org, instance: instance, case_name: CASE, target: TARGET)
  when "b"
    fake_control({ "reset" => true, "fail_azs_by_type" => { TARGET => %w[us-east-1a us-east-1c us-east-1e], "t4g.small" => %w[us-east-1a us-east-1c us-east-1e] } })
    build_run(org: org, instance: instance, case_name: CASE, target: TARGET)
  when "d"
    d_step = ENV.fetch("D_STEP", "1")
    fake_control({ "reset" => true, "fail_azs_by_type" => { TARGET => %w[us-east-1a us-east-1c us-east-1e], "t4g.small" => %w[us-east-1a us-east-1c us-east-1e] } })
    close_active_runs = ClickhouseResizeRun.where(cloud_instance_pid: instance.pid, status: %w[pending running cancelling])
    closed = close_active_runs.update_all(status: "cancelled", finished_at: Time.current, current_step: nil)
    shifted = nil
    if %w[2 3].include?(d_step)
      at = d_step == "2" ? 6.days.ago : 8.days.ago
      shifted = ClickhouseResizeRun.where(cloud_instance_pid: instance.pid).where.not(refusal_notified_at: nil).update_all(refusal_notified_at: at)
      log_calls("kind" => "clock_travel", "case" => CASE, "d_step" => d_step, "refusal_notified_at_set_to" => at.iso8601, "rows" => shifted)
    end
    log_calls("kind" => "harness_state", "case" => CASE, "d_step" => d_step, "closed_active_runs" => closed, "shifted_notified_rows" => shifted)
    build_run(org: org, instance: instance, case_name: "#{CASE}_#{d_step}", target: TARGET)
  when "e"
    fake_control({ "reset" => true, "run_instances_error" => "VcpuLimitExceeded", "run_instances_message" => "e2e7337 fake vCPU limit" })
    closed = ClickhouseResizeRun.where(cloud_instance_pid: instance.pid, status: %w[pending running cancelling]).update_all(status: "cancelled", finished_at: Time.current, current_step: nil)
    log_calls("kind" => "harness_state", "case" => CASE, "closed_active_runs" => closed)
    build_run(org: org, instance: instance, case_name: CASE, target: TARGET)
  when "f"
    fake_control({ "reset" => true })
    ClickhouseResizeRun.where(cloud_instance_pid: instance.pid, status: %w[pending running cancelling]).update_all(status: "cancelled", finished_at: Time.current, current_step: nil)
    ClickhouseResizeRun.where(cloud_instance_pid: "ci_#{TAG}_missing").delete_all
    missing = build_run(org: org, instance: instance, case_name: CASE, target: TARGET)
    missing.update_columns(steps: [], cloud_instance_pid: "ci_#{TAG}_missing")
    missing
  else
    raise "unknown CASE #{CASE}"
  end

log_calls("kind" => "run_start", "case" => CASE, "run_pid" => run.pid, "target" => TARGET)
puts "RUN_START pid=#{run.pid} case=#{CASE} target=#{TARGET}"

begin
  Clickhouse::TemporaryHaResize::ResizeRunJob.perform_now(run.pid)
rescue E2E7337Stop => e
  puts "E2E_STOP=#{e.message}"
rescue => e
  puts "JOB_RAISED=#{e.class}: #{e.message}"
  puts e.backtrace.first(10).join("\n")
end

run.reload
summary = {
  "kind" => "run_result", "case" => CASE, "run_pid" => run.pid, "status" => run.status,
  "cancel_trigger" => run.cancel_trigger, "refusal_reason" => run.refusal_reason,
  "failure_reason" => run.failure_reason, "cancel_reason" => run.cancel_reason,
  "refusal_notified_at" => run.refusal_notified_at&.iso8601,
  "new_node_pid" => run.new_node_pid, "tie_breaker_pid" => run.tie_breaker_pid,
  "steps" => run.steps&.map { |s| [ s["name"], s["status"] ] }, "payload" => run.status_payload
}
log_calls(summary)
puts "RUN_STATUS=#{run.status} CANCEL_TRIGGER=#{run.cancel_trigger.inspect} REFUSAL_REASON=#{run.refusal_reason.inspect} FAILURE_REASON=#{run.failure_reason.inspect} CANCEL_REASON=#{run.cancel_reason.inspect} NOTIFIED_AT=#{run.refusal_notified_at&.iso8601.inspect} NEW_NODE=#{run.new_node_pid.inspect} TIE=#{run.tie_breaker_pid.inspect}"
puts "STEPS=#{run.steps&.map { |s| [ s["name"], s["status"] ] }.inspect}"
puts "PAYLOAD=#{run.status_payload.to_json}"

run.scaling_event&.reload
puts "SCALING_EVENT status=#{run.scaling_event&.status} details=#{run.scaling_event&.details.to_json}"

%w[new_node_pid tie_breaker_pid].each do |col|
  pid = run.public_send(col)
  next if pid.blank?
  node = CloudInstance.find_by(pid: pid)
  next puts("#{col}=#{pid} NODE_MISSING") if node.nil?
  net = node.reload.instance_network
  info = {
    "kind" => "temp_node", "case" => CASE, "role_column" => col, "pid" => node.pid, "name" => node.name,
    "status" => node.status, "instance_type" => node.instance_type, "master_id" => node.master_id,
    "network" => net&.attributes&.slice("instance_id", "vpc_id", "subnet_id", "availability_zone", "security_group_id", "private_ip", "public_ip", "instance_type")
  }
  log_calls(info)
  puts "TEMP_NODE #{col}=#{pid} name=#{node.name} status=#{node.status} type=#{node.instance_type} network=#{info['network'].inspect}"
end

new_events = WebhookEvent.where(webhook_endpoint_pid: endpoint.pid).where.not(pid: before_event_pids).order(:created_at)
puts "NEW_WEBHOOK_EVENTS=#{new_events.count}"
new_events.each do |ev|
  ev_info = { "kind" => "webhook_event", "case" => CASE, "event_pid" => ev.pid, "event" => ev.event, "status_before_delivery" => ev.status, "payload" => ev.payload, "created_at" => ev.created_at.iso8601 }
  log_calls(ev_info)
  puts "WEBHOOK_EVENT #{ev.pid} event=#{ev.event} status=#{ev.status} payload=#{ev.payload.to_json}"
  begin
    Webhook::SendWebhookJob.perform_now(ev.pid)
  rescue => ex
    puts "WEBHOOK_DELIVERY_RAISED=#{ex.class}: #{ex.message}"
  end
  ev.reload
  delivery = { "kind" => "webhook_delivery", "case" => CASE, "event_pid" => ev.pid, "status" => ev.status, "response" => ev.response }
  log_calls(delivery)
  puts "WEBHOOK_DELIVERY #{ev.pid} status=#{ev.status} response=#{ev.response.inspect}"
end

all_notified = ClickhouseResizeRun.for_instance(instance.pid).where.not(refusal_notified_at: nil).order(:refusal_notified_at)
  .map { |r| { "run_pid" => r.pid, "refusal_reason" => r.refusal_reason, "refusal_notified_at" => r.refusal_notified_at.iso8601, "status" => r.status } }
puts "NOTIFIED_RUNS=#{all_notified.to_json}"
log_calls("kind" => "notified_runs", "case" => CASE, "runs" => all_notified)
puts "ALL_WEBHOOK_EVENTS_FOR_ENDPOINT=#{WebhookEvent.where(webhook_endpoint_pid: endpoint.pid).count}"
