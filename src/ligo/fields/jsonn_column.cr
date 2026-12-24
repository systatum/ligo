# Declares a native MySQL JSON column inside Marten's namespace so migrations find it.
class Marten::DB::Management::Column::Jsonn < Marten::DB::Management::Column::Base
  def clone
    self.class.new(@name, @primary_key, @null, @unique, @index, @default)
  end

  def sql_type(connection : Marten::DB::Connection::Base) : ::String
    ensure_mysql!(connection)
    "json"
  end

  def sql_quoted_default_value(connection : Marten::DB::Connection::Base) : ::String?
    ensure_mysql!(connection)
    json = default
    return if json.nil?

    hex = json.to_s.to_slice.hexstring
    "(CAST(CONVERT(X'#{hex}' USING utf8mb4) AS JSON))"
  end

  private def ensure_mysql!(connection : Marten::DB::Connection::Base) : Nil
    return if connection.scheme == "mysql"

    raise NotImplementedError.new("jsonn columns need MySQL, not #{connection.scheme}")
  end
end

module Marten::DB::Management::Column
  register "jsonn", Jsonn
end
