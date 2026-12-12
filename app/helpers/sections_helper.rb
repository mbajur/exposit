module SectionsHelper
  # Options for the "Parent section" select: all sections in tree order, indented by depth,
  # without `section` itself and its sub-sections (they can't become its parent).
  def section_parent_options(section)
    excluded = section.persisted? ? section.self_and_descendants.ids : []

    Section.tree.filter_map do |candidate, depth|
      next if excluded.include?(candidate.id)

      [ "#{"— " * depth}#{candidate.title}", candidate.id ]
    end
  end
end
