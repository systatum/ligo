# Lets jsonn fields take plain lists in new, create! and update! without to_s parsing.
module Ligo::JsonnLists
  alias PlainList = Array(::String) | Array(::Int64) | Array(::Int32) | Array(::Float64) |
                    Array(::Bool) | Array(::JSON::Any)

  def set_field_values(values : Hash | NamedTuple)
    super(parse_jsonn_lists(values))
  end

  private def initialize_field_values(kwargs)
    super(parse_jsonn_lists(kwargs))
  end

  # Parses plain lists given to jsonn fields into the value type each field exposes.
  private def parse_jsonn_lists(values : T) forall T
    {% if T < NamedTuple && T.keys.empty? %}
      values
    {% else %}
      values.to_h.to_h do |key, value|
        field = jsonn_field(key.to_s)
        parsed = value.is_a?(PlainList) && field ? field.parse(value.to_json) : value
        {key.to_s, parsed}
      end
    {% end %}
  end

  private def jsonn_field(name : ::String) : Ligo::JsonnField?
    self.class.fields.find { |field| field.id == name }.as?(Ligo::JsonnField)
  end
end
