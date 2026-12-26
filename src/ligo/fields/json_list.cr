# Holds a jsonn list as a read-only typed value, such as Ligo::JsonList(String).
# Exists because Marten only assigns values from its Field::Any union, and adding Array
# to that union makes every id__in filter treat the whole list as one value.
# Build it with Ligo::JsonList.new(array); it is stored as a plain JSON array.
struct Ligo::JsonList(T)
  include JSON::Serializable
  include Enumerable(T)

  @items : Array(T)

  # Copies the items so later changes to the source array cannot leak in.
  def initialize(items : Array(T) = [] of T)
    @items = items.dup
  end

  # Parses a plain JSON array, matching what to_json writes.
  def self.new(pull : JSON::PullParser)
    new(Array(T).new(pull))
  end

  # Writes the items as a plain JSON array instead of an object.
  def to_json(json : JSON::Builder) : Nil
    @items.to_json(json)
  end

  def size : Int32
    @items.size
  end

  # Yields items without exposing the array, which keeps the list read-only.
  def each(& : T ->) : Nil
    @items.each { |item| yield item }
  end

  # Compares against a plain array so callers can match literals.
  def ==(other : Array) : Bool
    @items == other
  end
end
