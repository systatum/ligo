# Carries the request's performer id onto jobs it enqueues, and restores it
# on the worker Fiber that executes them - so `Current.user`/`current_user`
# resolve the same way inside a job as they did in the request that queued it.
class PerformerContextPropagator < Sidekiq::Middleware::ClientEntry
  def call(job : Sidekiq::Job, ctx : Sidekiq::Context, &block : -> Bool) : Bool
    if (performer_id = Current.performer_id)
      job.extra_params = job.extra_params.merge({"performer_id" => JSON::Any.new(performer_id)})
    end
    if (tag = Current.tag)
      job.extra_params = job.extra_params.merge({"changelog_tag" => JSON::Any.new(tag)})
    end

    yield
  end
end

class PerformerContextRestorer < Sidekiq::Middleware::ServerEntry
  def call(job : Sidekiq::Job, ctx : Sidekiq::Context, &block : -> Bool) : Bool
    performer_id = job.extra_params["performer_id"]?.try(&.as_i64?)
    Current.set_performer_id(performer_id)
    Current.set_tag(job.extra_params["changelog_tag"]?.try(&.as_s?))

    yield
  ensure
    Current.clear
  end
end
