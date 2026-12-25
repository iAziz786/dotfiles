require "action_dispatch/testing/integration"
TAG = "e2e7337"
S = __dir__
CALLS = "#{S}/calls.log"

user = User.find_by!(pid: "usr_#{TAG}_1")
token = "e2e7337-token-#{user.pid}"
decoded = {
  "sub" => user.firebase_uid, "email" => user.email, "email_verified" => true,
  "firebase" => { "sign_in_provider" => "password" },
  "auth_time" => Time.now.to_i, "iat" => Time.now.to_i, "exp" => 1.hour.from_now.to_i
}
Firebase::Authenticator.define_singleton_method(:verify_token) { |_t| decoded }

session = ActionDispatch::Integration::Session.new(Rails.application)
label = ENV.fetch("LABEL", "request")
path = ENV.fetch("REQ_PATH")
headers = { "Authorization" => "Bearer #{token}" }
session.get path, headers: headers
entry = "=== #{label} GET #{path} #{Time.now.utc.iso8601}\nHTTP_STATUS: #{session.response.status}\n#{session.response.body}\n"
File.open(CALLS, "a") { |f| f.write(entry) }
puts entry
