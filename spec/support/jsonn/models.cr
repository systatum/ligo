class JsonnSpecProfile
  include JSON::Serializable

  getter name : String

  def initialize(@name : String)
  end
end

class JsonnSpecRecord < Ligo::Model
  field :id, :big_int, primary_key: true, auto: true
  field :document, :jsonn, null: true, blank: true
  field :settings, :jsonn, default: JSON.parse(%({"flags": []}))
  field :tags, :jsonn, serializable: Ligo::JsonList(String),
    default: Ligo::JsonList(String).new
  field :quoted_tags, :jsonn, serializable: Ligo::JsonList(String),
    default: Ligo::JsonList.new(["it's \\ \"x\""])
  field :member_ids, :jsonn, serializable: Ligo::JsonList(Int64), null: true, blank: true
  field :profile, :jsonn, serializable: JsonnSpecProfile, null: true, blank: true
end
