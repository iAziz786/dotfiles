conn = ActiveRecord::Base.connection
tag_tables = conn.select_values("SELECT table_name FROM information_schema.tables WHERE table_schema = 'public' AND table_type = 'BASE TABLE' ORDER BY table_name")
  .reject { |t| %w[schema_migrations ar_internal_metadata].include?(t) }

def tagged(conn, t)
  conn.select_value(%(SELECT count(*) FROM "#{t}" AS row WHERE row::text ILIKE '%e2e7337%')).to_i
rescue => e
  -1
end

pid_columns = %w[cloud_instances agents clickhouse_resize_runs webhook_events agent_tokens]
collected = {}
pid_columns.each do |t|
  if t == "cloud_instances"
    collected[t] = conn.select_values(%(SELECT pid FROM cloud_instances WHERE row_text(t) ILIKE '%e2e7337%')) rescue conn.select_values(%(SELECT pid FROM cloud_instances AS row WHERE row::text ILIKE '%e2e7337%'))
  else
    collected[t] = conn.select_values(%(SELECT pid FROM "#{t}" AS row WHERE row::text ILIKE '%e2e7337%'))
  end
end
collected["cloud_instance_names"] = conn.select_values(%(SELECT name FROM cloud_instances AS row WHERE row::text ILIKE '%e2e7337%')).compact
puts "COLLECTED_PIDS=#{collected.transform_values(&:size).to_json}"

deleted = Hash.new(0)
errors = {}
12.times do
  changed = false
  tag_tables.each do |t|
    n = tagged(conn, t)
    next if n <= 0
    begin
      c = conn.delete(%(DELETE FROM "#{t}" AS row WHERE row::text ILIKE '%e2e7337%'))
      deleted[t] += c
      changed = true if c > 0
    rescue => e
      errors[t] = "#{e.class}: #{e.message.lines.first.to_s.strip[0, 160]}"
    end
  end
  break unless changed
end
puts "DELETED=#{deleted.to_json}"
puts "DELETE_ERRORS=#{errors.to_json}"

remaining = {}
tag_tables.each do |t|
  n = tagged(conn, t)
  remaining[t] = n if n > 0
end
puts "REMAINING_TAGGED=#{remaining.to_json}"

all_pids = collected.values.flatten.compact.uniq
untagged_remaining = {}
tag_tables.each do |t|
  all_pids.each_slice(200) do |slice|
    cond = slice.map { |p| conn.quote("%#{p}%") }.map { |q| "row::text ILIKE #{q}" }.join(" OR ")
    n = conn.select_value(%(SELECT count(*) FROM "#{t}" AS row WHERE #{cond})).to_i
    untagged_remaining[t] = (untagged_remaining[t] || 0) + n if n > 0
  end
rescue => e
  untagged_remaining[t] = -1
end
puts "REMAINING_BY_COLLECTED_PIDS=#{untagged_remaining.to_json}"
File.write("/private/tmp/claude-501/-Users-aziz-Documents-github-com-selfhost-dev-selfhost/942dc7ef-d896-4f0b-bbcc-4aa56dbfc204/scratchpad/orch7337/e2e/cleanup_result.json", JSON.pretty_generate({ deleted: deleted, errors: errors, remaining_tagged: remaining, remaining_by_pids: untagged_remaining, collected: collected.transform_values(&:size) }))
