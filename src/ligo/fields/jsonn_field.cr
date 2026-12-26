# Stores JSON in a native MySQL JSON column, typed through the serializable option.
class Ligo::JsonnField < Marten::DB::Field::Base
  alias AdditionalType = ::JSON::Any | ::JSON::Serializable
  alias Parser = Proc(::String, ::JSON::Any | ::JSON::Serializable)

  # Caps documents well below the 16 MiB packet crystal-mysql can read back.
  MAX_DOCUMENT_BYTES = 8 * 1024 * 1024

  def initialize(
    @id : ::String,
    @primary_key = false,
    @default : ::JSON::Any | ::JSON::Serializable | Nil = nil,
    @blank = false,
    @null = false,
    @unique = false,
    @index = false,
    @db_column = nil,
    **kwargs,
  )
    ensure_safe_default!
  end

  # Holds the parser the model macro builds for the field's value type.
  setter parser : Parser = ->(json : ::String) { ::JSON.parse(json).as(AdditionalType) }

  # Parses a JSON document into the value type this field exposes.
  def parse(json : ::String) : ::JSON::Any | ::JSON::Serializable
    @parser.call(json)
  end

  # Returns a fresh copy of the default so records never share one mutable value.
  def default : ::JSON::Any | ::JSON::Serializable | Nil
    case value = @default
    when ::JSON::Any
      value.clone
    else
      value
    end
  end

  def from_db(value) : ::String?
    case value
    when ::JSON::PullParser
      ::JSON::Any.new(value).to_json
    when Nil | ::String
      value.as?(Nil | ::String)
    else
      raise_unexpected_field_value(value)
    end
  end

  def from_db_result_set(result_set : ::DB::ResultSet) : ::String?
    from_db(result_set.read(::JSON::PullParser | ::String | Nil))
  end

  def to_column : Marten::DB::Management::Column::Base?
    Marten::DB::Management::Column::Jsonn.new(
      db_column!,
      null: null?,
      unique: unique?,
      index: index?,
      default: to_db(@default)
    )
  end

  def to_db(value) : ::DB::Any
    json = serialize(value)
    raise ArgumentError.new(oversized_message) if oversized?(json)

    json
  end

  def validate(record, value)
    return unless oversized?(serialize(value))

    record.errors.add(id, oversized_message, type: :too_large)
  end

  private def serialize(value) : ::String?
    case value
    when Nil
      nil
    when ::JSON::Any, ::JSON::Serializable
      value.to_json
    else
      raise_unexpected_field_value(value)
    end
  end

  private def ensure_safe_default! : Nil
    case @default
    when Nil, ::JSON::Any, Ligo::JsonList
      nil
    else
      raise ArgumentError.new("jsonn defaults must be JSON::Any or Ligo::JsonList")
    end
  end

  private def oversized?(json : ::String?) : Bool
    json.try(&.bytesize.> MAX_DOCUMENT_BYTES) || false
  end

  private def oversized_message : ::String
    "is larger than #{MAX_DOCUMENT_BYTES} bytes"
  end

  # :nodoc:
  macro contribute_to_model(model_klass, field_id, field_ann, kwargs)
    {% field_kwargs = kwargs.is_a?(NilLiteral) ? nil : kwargs %}
    {% serializable_klass = field_kwargs && field_kwargs[:serializable] %}
    {% value_klass = serializable_klass ? serializable_klass.resolve : ::JSON::Any %}
    {% object_klass = value_klass != ::JSON::Any %}
    {% json_list = value_klass.name.starts_with?("Ligo::JsonList(") %}
    {% list_item = json_list ? value_klass.type_vars.first : nil %}
    {% if object_klass && !value_klass.ancestors.includes?(::JSON::Serializable) %}
      {% raise "jsonn serializable must include JSON::Serializable" %}
    {% end %}

    class ::{{ model_klass }}
      register_field(
        {{ @type }}.new(
          {{ field_id.stringify }},
          {% unless kwargs.is_a?(NilLiteral) %}**{{ kwargs }}{% end %}
        ).tap do |field|
          field.parser = ->(json : ::String) {
            {{ value_klass }}.from_json(json).as(::JSON::Any | ::JSON::Serializable)
          }
        end
      )

      {% if !model_klass.resolve.abstract? %}
        @[Marten::DB::Model::Table::FieldInstanceVariable(
          field_klass: {{ @type }},
          field_kwargs: {{ field_kwargs }},
          field_type: {{ object_klass ? ::JSON::Serializable : value_klass }} | Nil,
          model_klass: {{ model_klass }}
        )]

        @{{ field_id }} : {{ value_klass }}?

        def {{ field_id }} : {{ value_klass }}?
          @{{ field_id }}
        end

        def {{ field_id }}=({{ field_id }} : ::String?)
          @{{ field_id }} = {{ field_id }}.try { |doc| {{ value_klass }}.from_json(doc) }
        end

        def {{ field_id }}=(@{{ field_id }} : {{ value_klass }}?); end

        {% if list_item %}
          def {{ field_id }}=(items : Array({{ list_item }}))
            @{{ field_id }} = {{ value_klass }}.new(items)
          end
        {% end %}

        {% if object_klass %}
          def {{ field_id }}=({{ field_id }} : ::JSON::Serializable)
            @{{ field_id }} = {{ field_id }}.as({{ value_klass }})
          end
        {% end %}

        def {{ field_id }}!
          {{ field_id }}.not_nil!
        end

        def {{ field_id }}?
          self.class.get_field({{ field_id.stringify }}).getter_value?({{ field_id }})
        end
      {% end %}
    end
  end
end

Marten::DB::Field.register "jsonn", Ligo::JsonnField
