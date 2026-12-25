conn = ActiveRecord::Base.connection
tables = conn.select_values("SELECT table_name FROM information_schema.tables WHERE table_schema = 'public' AND table_type = 'BASE TABLE' ORDER BY table_name")
hits = {}
tables.each do |t|
  next if t == "schema_migrations" || t == "ar_internal_metadata"
  begin
    n = conn.select_value(%(SELECT count(*) FROM "#{t}" AS row WHERE row::text ILIKE '%e2e7337%')).to_i
    hits[t] = n if n > 0
  rescue => e
    hits["#{t} (ERROR #{e.class}: #{e.message[0, 80]})"] = -1
  end
end
puts "TAGGED_ROWS=#{hits.to_json}"
puts "TAGGED_TABLES=#{hits.keys.length}"
sq = conn.select_all("SELECT id, active_job_id, class_name, created_at, substr(arguments::text,1,160) AS args FROM solid_queue_jobs ORDER BY created_at DESC LIMIT 40").to_a
puts "SOLID_QUEUE_JOBS_TOTAL=#{conn.select_value('SELECT count(*) FROM solid_queue_jobs')}"
sq.each { |r| puts "SQJOB #{r['id']} #{r['class_name']} #{r['created_at']} #{r['args']}" }
%w[solid_queue_ready_executions solid_queue_claimed_executions solid_queue_scheduled_executions solid_queue_failed_executions solid_queue_blocked_executions solid_queue_processes solid_queue_recurring_executions solid_queue_semaphores].each do |t|
  puts "#{t}=#{conn.select_value(%(SELECT count(*) FROM "#{t}"))}"
end
