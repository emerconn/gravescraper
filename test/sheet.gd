extends SceneTree
# Lays pictures out on one page. sheet.mjs says how.

const LINE := 20 # how high a line of text is
var server := TextServerManager.get_primary_interface()

func _init() -> void:
	var job: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://job.json"))
	var column := int(job.column)
	var across := int(job.across)
	var small: Array[Image] = []
	var texts: Array[String] = []
	var row := 0
	for c: Dictionary in job.cells:
		var i := Image.load_from_file(c.file)
		var says: String = c.text
		var to: Image = Image.load_from_file(c.against) if c.get("against") else null
		var differ := ""
		if to and to.get_size() == i.get_size():
			i.convert(Image.FORMAT_RGBA8)
			to.convert(Image.FORMAT_RGBA8)
			differ = ", %.2f of 255 on average" % i.compute_image_metrics(to, false).mean
		shrink(i, column)
		if to:
			shrink(to, column)
			var parts := apart(i, to)
			if c.get("diff"):
				i = parts[1]
			else:
				says += "   %.2f%% of the picture looks different%s" % [parts[0], differ]
				print("SAYS " + says)
		small.append(i)
		texts.append(says)
		row = maxi(row, i.get_height() + LINE)
	var page := Image.create_empty(column * across, ceili(float(small.size()) / across) * row + job.lines.size() * LINE + 4, false, Image.FORMAT_RGBA8)
	page.fill(Color.BLACK)
	for k in small.size():
		var at := Vector2i(k % across * column, k / across * row)
		write(page, at, texts[k])
		page.blit_rect(small[k], Rect2i(Vector2i.ZERO, small[k].get_size()), at + Vector2i(0, LINE))
	for k in job.lines.size():
		write(page, Vector2i(0, page.get_height() - (job.lines.size() - k) * LINE), job.lines[k])
	page.save_png("res://sheet.png")
	quit()

func shrink(i: Image, column: int) -> void:
	i.convert(Image.FORMAT_RGBA8)
	i.resize(column - 4, i.get_height() * (column - 4) / i.get_width(), Image.INTERPOLATE_TRILINEAR)
	i.clear_mipmaps()

# How many percent of the pixels look different, and what is different, eight times as bright.
func apart(a: Image, b: Image) -> Array:
	var one := a.get_data()
	var two := b.get_data()
	var seen := 0
	for i in range(0, mini(one.size(), two.size()), 4):
		var most := 0
		for k in 3:
			var d := absi(one[i + k] - two[i + k])
			most = maxi(most, d)
			one[i + k] = mini(d * 8, 255)
		seen += int(most > 12)
	return [seen * 400.0 / one.size(), Image.create_from_data(a.get_width(), a.get_height(), false, Image.FORMAT_RGBA8, one)]

# Text without a screen: the letters come as little pictures, and each letter is laid on the page.
func write(page: Image, at: Vector2i, text: String) -> void:
	var line := server.create_shaped_text()
	server.shaped_text_add_string(line, text, ThemeDB.fallback_font.get_rids(), 14)
	server.shaped_text_shape(line)
	var pen := Vector2(at.x + 2, at.y + server.shaped_text_get_ascent(line))
	for g: Dictionary in server.shaped_text_get_glyphs(line):
		var size := Vector2i(g.font_size, 0)
		server.font_render_glyph(g.font_rid, size, g.index)
		var letters := server.font_get_texture_image(g.font_rid, size, server.font_get_glyph_texture_idx(g.font_rid, size, g.index))
		if letters:
			letters.convert(Image.FORMAT_RGBA8)
			page.blend_rect(letters, Rect2i(server.font_get_glyph_uv_rect(g.font_rid, size, g.index)), Vector2i(pen + server.font_get_glyph_offset(g.font_rid, size, g.index)))
		pen.x += g.advance
	server.free_rid(line)
