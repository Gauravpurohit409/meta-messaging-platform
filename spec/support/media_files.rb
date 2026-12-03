require "base64"
require "fileutils"

# Small files with real magic bytes, so Active Storage identifies them the way it would in production.
module MediaFiles
  DIRECTORY = Rails.root.join("tmp/spec_media")

  CONTENT = {
    png: Base64.decode64("iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNkYPhfDwAChwGA60e6kgAAAABJRU5ErkJggg=="),
    jpg: Base64.decode64("/9j/4AAQSkZJRgABAQEAYABgAAD/2wBDAAMCAgMCAgMDAwMEAwMEBQgFBQQEBQoHBwYIDAoMDAsKCwsNDhIQDQ4RDgsLEBYQERMUFRUVDA8XGBYUGBIUFRT/2wBDAQMEBAUEBQkFBQkUDQsNFBQUFBQUFBQUFBQUFBQUFBQUFBQUFBQUFBQUFBQUFBQUFBQUFBQUFBQUFBQUFBQUFBT/wAARCAABAAEDASIAAhEBAxEB/8QAHwAAAQUBAQEBAQEAAAAAAAAAAAECAwQFBgcICQoL/8QAtRAAAgEDAwIEAwUFBAQAAAF9AQIDAAQRBRIhMUEGE1FhByJxFDKBkaEII0KxwRVS0fAkM2JyggkKFhcYGRolJicoKSo0NTY3ODk6Q0RFRkdISUpTVFVWV1hZWmNkZWZnaGlqc3R1dnd4eXqDhIWGh4iJipKTlJWWl5iZmqKjpKWmp6ipqrKztLW2t7i5usLDxMXGx8jJytLT1NXW19jZ2uHi4+Tl5ufo6erx8vP09fb3+Pn6/9oADAMBAAIRAxEAPwD3+iiigD/2Q=="),
    pdf: "%PDF-1.4\n1 0 obj<</Type/Catalog>>endobj\ntrailer<</Root 1 0 R>>\n%%EOF\n".b,
    mp4: "\x00\x00\x00\x18ftypmp42\x00\x00\x00\x00mp42isom".b,
    txt: "plain text\n".b
  }.freeze

  CONTENT_TYPES = {
    png: "image/png", jpg: "image/jpeg", pdf: "application/pdf", mp4: "video/mp4", txt: "text/plain"
  }.freeze

  module_function

  def path(kind, name: nil, bytes: nil)
    FileUtils.mkdir_p(DIRECTORY)
    file = DIRECTORY.join(name || "sample.#{kind}")
    content = CONTENT.fetch(kind)
    content += "\0".b * (bytes - content.bytesize) if bytes && bytes > content.bytesize
    File.binwrite(file, content)
    file.to_s
  end

  def upload(kind, name: nil, bytes: nil)
    Rack::Test::UploadedFile.new(path(kind, name: name, bytes: bytes), CONTENT_TYPES.fetch(kind))
  end

  def attachable(kind, name: nil, bytes: nil)
    file = path(kind, name: name, bytes: bytes)
    { io: File.open(file, "rb"), filename: File.basename(file), content_type: CONTENT_TYPES.fetch(kind) }
  end
end
