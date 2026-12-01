module SlugLookup
  # Resolve a slug to the model's internal primary key. The slug itself is the
  # public identifier; the returned integer is only used for database queries.
  macro included
    def self.unslug_id(slug : String?) : Int64?
      return nil if slug.nil? || slug.empty?

      self.unscoped.filter(slug: slug).first.try(&.pk).try(&.to_i64)
    end
  end
end
