TAG = "e2e7337"

org = Organization.find_or_create_by!(pid: "org_#{TAG}_1") do |o|
  o.name = "#{TAG}-org"
  o.slug = "#{TAG}-org"
end

role = Role.find_by(slug: "owner") || Role.create!(
  pid: "role_#{TAG}_owner", slug: "owner", name: "Owner", priority: 100, system_defined: true
)

user = User.find_or_create_by!(pid: "usr_#{TAG}_1") do |u|
  u.firebase_uid = "firebase_#{TAG}_1"
  u.email = "#{TAG}@example.com"
  u.display_name = "#{TAG} user"
  u.email_verified = true
  u.status = "active"
end
org.update!(user_pid: user.pid)

OrganizationMembership.find_or_create_by!(organization_pid: org.pid, user_pid: user.pid) do |m|
  m.pid = "om_#{TAG}_1"
  m.role = role
  m.status = "active"
  m.joined_at = Time.current
end

agent = Agent.find_by(pid: "agent_#{TAG}_1") || Agent.create!(
  organization: org, user: user, pid: "agent_#{TAG}_1",
  fingerprint: "fp_#{TAG}", public_key: "pk_#{TAG}", public_key_type: "RSA",
  token_id: "tid_#{TAG}", token_key_hash: "thash_#{TAG}",
  last_heartbeat_at: Time.current
)

%w[t4g.small t4g.medium t4g.large t4g.xlarge t4g.2xlarge].each do |type|
  Sku.find_by(pid: "sku_#{TAG}_#{type.tr('.', '_')}") || Sku.create!(
    pid: "sku_#{TAG}_#{type.tr('.', '_')}", name: "#{TAG} #{type}", resource_type: type,
    region: "us-east-1", cloud_provider: "aws", hourly_rate_cents: 100,
    base_rate_cents: 100, rate_unit: "hourly", active: true
  )
end

%w[arm64 amd64].each_with_index do |arch, i|
  UbuntuEc2Image.find_or_create_by!(region: "us-east-1", architecture: arch, version: CloudProvider::Aws::CanonicalUbuntuAmi::VERSION) do |img|
    img.ami_id = "ami-#{TAG}#{i}"
    img.build_date = "20261201"
    img.release_name = "Noble Numbat"
  end
end

instance = CloudInstance.find_by(pid: "ci_#{TAG}_1") || CloudInstance.create!(
  pid: "ci_#{TAG}_1", organization: org, user: user, agent: agent,
  instance_id: "i-#{TAG}master", instance_type: "t4g.medium", region: "us-east-1",
  name: "#{TAG}-ch", status: "running", type_of_dbms: "clickhouse", role: "master",
  group_id: "grp_#{TAG}", cloud_provider: "aws", username: "default",
  db_version: "26.8", db_port: 8123,
  init_pg_pass: "Password123!", shdev_admin_pass: "Password123!", repl_admin_pass: "Password123!",
  storage_type: "gp3", storage_size: 50, storage_iops: 3000, storage_throughput: 125,
  multi_az: false, delete_protection: false, backup_enabled: false,
  engine_config: { "storage_mode" => "object_storage", "s3_bucket" => "#{TAG}-bucket" },
  cloud_credential_id: nil,
  billable_sku_pid: Sku.find_by!(pid: "sku_#{TAG}_t4g_medium").pid
)

instance.instance_network.update_columns(
  instance_id: "i-#{TAG}master", private_ip: "10.73.1.10", public_ip: "54.0.0.1",
  vpc_id: "vpc-#{TAG}", subnet_id: "subnet-#{TAG}-a", availability_zone: "us-east-1a",
  security_group_id: "sg-#{TAG}", public_access: true
)

endpoint = WebhookEndpoint.find_by(pid: "whe_#{TAG}_1")
if endpoint.nil?
  endpoint = WebhookEndpoint.new(
    pid: "whe_#{TAG}_1", organization_pid: org.pid,
    url: "https://localhost:31338/hook/#{TAG}",
    subscribed_events: [ "instance.scaling_failed" ]
  )
  endpoint.save!
end

ledger = CreditLedger.find_by(pid: "cl_#{TAG}_1")
if ledger.nil?
  CreditLedger.create!(
    pid: "cl_#{TAG}_1", organization_pid: org.pid, amount_cents: 1_000_000,
    remaining_cents: 1_000_000, entry_type: "topup", description: "#{TAG} topup",
    expires_at: 30.days.from_now
  )
end

api_key = ApiKey.active.find_by(organization_pid: org.pid, name: "#{TAG}-key")
if api_key.nil?
  issued = ApiKey.issue!(organization: org, name: "#{TAG}-key", role: role, expires_at: 1.day.from_now, created_by: user)
  File.write("#{__dir__}/api_key.txt", issued.secret)
  api_key = issued
end

puts "org=#{org.pid} user=#{user.pid} agent=#{agent.pid} instance=#{instance.pid} endpoint=#{endpoint.pid} api_key=#{api_key.pid}"
puts "network=#{instance.reload.instance_network.attributes.slice('instance_id','vpc_id','subnet_id','availability_zone','security_group_id','private_ip','public_ip','public_access').inspect}"
puts "webhook_events=#{WebhookEvent.where(webhook_endpoint_pid: endpoint.pid).count}"
