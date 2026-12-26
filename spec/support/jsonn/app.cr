# Registers a spec-only app so jsonn spec models get database tables.
class JsonnSpecApp < Marten::App
  label "jsonn_spec"
end

Marten.configure :test do |config|
  config.installed_apps << JsonnSpecApp
end
