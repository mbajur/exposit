# The drops for one shown page and its site's published nodes, one per node, so `page` in a template
# is the same as that node in `nodes`.
#
# A node's description, blocks, cover or file are loaded when a template first uses them. To not query for
# each node in a loop, some are loaded together:
#
# 1. the shown page's alone, as many templates use only those,
# 2. any other node's with its siblings', as the template is probably looping over them,
# 3. once that isn't enough (a loop over the children of several nodes), all the remaining ones.
class Node::DropTree
  def initialize(page)
    @page = page
    @drops = {}
    @first_blocks = {}
    @first_photos = {}
    @covers = {}
    @loaded = Hash.new { |loaded, content| loaded[content] = Set.new }
  end

  def page
    drop(@page)
  end

  def roots
    children_of(nil)
  end

  def children_of(id)
    nodes_by_parent.fetch(id, []).map { drop(it) }
  end

  # In order, at most Node::Drop::BLOCKS_LIMIT.
  def first_blocks_of(node)
    load(:blocks, node)
    @first_blocks.fetch(node.id, [])
  end

  # The media of the node's first photo.
  def cover_of(node)
    load(:cover, node)
    @covers[node.id]
  end

  # Saves looking for the node's cover. The blocks are its first ones, however many.
  def remember_first_photo(node, blocks)
    photo = blocks.find(&:photo?)
    @first_photos[node.id] = photo if photo
  end

  def loaded?(content, node)
    @loaded[content].include?(node)
  end

  def all_blocks_loaded?(node)
    loaded?(:blocks, node) && first_blocks_of(node).size < Node::Drop::BLOCKS_LIMIT
  end

  # content is :description, :blocks, :cover or :file.
  def load(content, node)
    loaded = @loaded[content]
    return if loaded.include?(node)

    batch = if node == @page
      [ node ]
    elsif (loaded - [ @page ]).empty?
      nodes_by_parent.fetch(node.parent_id)
    else
      nodes
    end
    batch -= loaded.to_a

    preload(content, batch)
    loaded.merge(batch)
  end

  private
    def drop(node)
      @drops[node] ||= node.class::Drop.new(node, self)
    end

    # With the page's own record in place of a second copy of it.
    def nodes
      @nodes ||= Node.where(site_id: @page.site_id).published.order(:position).map { it == @page ? @page : it }
    end

    def nodes_by_parent
      @nodes_by_parent ||= nodes.group_by(&:parent_id)
    end

    def preload(content, nodes)
      case content
      when :description
        preload_associations(nodes, :rich_text_description)
      when :blocks
        blocks = Block.first_of_each(nodes.select(&:has_blocks?), Node::Drop::BLOCKS_LIMIT)
        @first_blocks.merge!(Block.preload_contents(blocks).group_by(&:node_id))
      when :cover
        preload_covers(nodes.select(&:has_blocks?))
      when :file
        preload_associations(nodes.grep(FileNode), file_attachment: :blob)
      end
    end

    # Reads the photos from the database only for the nodes whose loaded blocks don't tell.
    def preload_covers(nodes)
      nodes.each { remember_first_photo(it, @first_blocks.fetch(it.id, [])) }
      unknown = nodes.reject { @first_photos.key?(it.id) || all_blocks_loaded?(it) }
      if unknown.any?
        photos = Block.first_photo_of_each(unknown).preload(blockable: { file_attachment: :blob })
        @first_photos.merge!(photos.index_by(&:node_id))
      end

      media = @first_photos.slice(*nodes.map(&:id)).transform_values(&:media)
      @covers.merge!(media.transform_values { Media::Drop.new(it, loaded_with: media.values) })
    end

    def preload_associations(records, associations)
      ActiveRecord::Associations::Preloader.new(records: records, associations: associations).call
    end
end
