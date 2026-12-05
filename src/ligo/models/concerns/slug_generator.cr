module SlugGenerator
  # What characters can be used to generate the Slug.
  # Characters chosen to avoid visual ambiguity
  CHARACTER_SET = "23456789ABCDEFHJKLMNPQRTUVWXY"

  # Bound the retry loop so a broken/overloaded database cannot spin forever.
  MAX_GENERATION_ATTEMPTS = 10

  class ExhaustedError < Exception
  end

  # Generates a random slug/code string
  def self.generate(size : Int32 = 6, alphabet : String = CHARACTER_SET) : String
    Nanoid.generate(
      size: size,
      alphabet: alphabet,
      secure: true
    )
  end

  # Generate during validation, not initialization: model creation can happen
  # inside a caller's transaction, and querying from after_initialize can
  # contend with the already checked-out connection.
  private def generate_slug
    return unless new_record?

    slug_size = 6 # default is 6 in length
    self.class.fields.each do |field|
      if field.id == "slug"
        field = field.as(Marten::DB::Field::String)
        slug_size = field.max_size
      end
    end

    MAX_GENERATION_ATTEMPTS.times do
      candidate = SlugGenerator.generate(slug_size)
      unless self.class.unscoped.filter(slug: candidate).exists?
        self.slug = candidate
        return
      end
    end

    raise ExhaustedError.new(
      "Unable to generate a unique slug after #{MAX_GENERATION_ATTEMPTS} attempts"
    )
  end

  macro included
    include SlugLookup
    before_validation :generate_slug

    # find record by the slug field
    def self.filter_by_slug(slug : String, unscoped : Bool = false)
      if unscoped
        self.unscoped.filter(slug: slug)
      else
        filter(slug: slug)
      end
    end

    def self.get_by_slug!(slug : String)
      get!(slug: slug)
    end
  end
end
