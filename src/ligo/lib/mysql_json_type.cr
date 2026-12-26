# Reads native JSON columns as strings, since crystal-mysql has no decoder for type 245.
struct MySql::Type::LigoJson < MySql::Type
  JSON_TYPE_CODE = 0xf5u8

  @@hex_value = JSON_TYPE_CODE

  def self.db_any_type
    ::String
  end

  def self.read(packet)
    packet.read_lenenc_string
  end

  def self.parse(str : ::String)
    str
  end
end

MySql::Type.types_by_code[MySql::Type::LigoJson::JSON_TYPE_CODE] ||= MySql::Type::LigoJson
