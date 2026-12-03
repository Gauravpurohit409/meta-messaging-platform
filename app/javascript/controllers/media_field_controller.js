import { Controller } from "@hotwired/stimulus"

const ICONS = {
  IMAGE: "<svg viewBox=\"0 0 24 24\" class=\"h-8 w-8\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"1.5\" aria-hidden=\"true\"><rect x=\"3\" y=\"4\" width=\"18\" height=\"16\" rx=\"2\"/><circle cx=\"9\" cy=\"10\" r=\"1.6\"/><path d=\"m4 18 5-5 4 4 3-3 4 4\"/></svg>",
  VIDEO: "<svg viewBox=\"0 0 24 24\" class=\"h-8 w-8\" fill=\"currentColor\" aria-hidden=\"true\"><circle cx=\"12\" cy=\"12\" r=\"10\" opacity=\".25\"/><path d=\"M10 8.5v7l6-3.5z\"/></svg>",
  DOCUMENT: "<svg viewBox=\"0 0 24 24\" class=\"h-8 w-8\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"1.5\" aria-hidden=\"true\"><path d=\"M7 3h7l5 5v13H7z\"/><path d=\"M14 3v5h5M10 13h6M10 17h6\"/></svg>"
}

export default class extends Controller {
  static targets = [ "file", "url", "error", "preview", "formatInput" ]
  static values = {
    format: String,
    rules: Object,
    required: Boolean,
    existingSrc: String,
    existingName: String
  }

  connect() {
    this.objectUrl = null
    this.refresh()
  }

  disconnect() {
    this.releaseObjectUrl()
  }

  get format() {
    const checked = this.hasFormatInputTarget && this.formatInputTargets.find((input) => input.checked)
    return checked ? checked.value : this.formatValue
  }

  get rule() {
    return this.rulesValue[this.format]
  }

  fileChanged() {
    if (this.chosenFile && this.hasUrlTarget) this.urlTarget.value = ""
    this.touched = true
    this.refresh()
  }

  urlChanged() {
    if (this.urlTarget.value.trim() !== "" && this.hasFileTarget) this.fileTarget.value = ""
    this.touched = true
    this.refresh()
  }

  showRequired() {
    this.touched = true
    this.refresh()
    if (this.hasErrorTarget) this.errorTarget.scrollIntoView({ block: "center", behavior: "smooth" })
  }

  refresh() {
    const rule = this.rule
    if (!rule) {
      this.setProblem("")
      this.paintPreviews(null)
      return
    }

    if (this.hasFileTarget) this.fileTarget.accept = [ ...rule.content_types, ...rule.extensions.map((extension) => `.${extension}`) ].join(",")

    const problem = this.problem(rule)
    const missing = !problem && this.requiredValue && !this.hasMedia
    this.setProblem(problem || (missing ? "Add a file or paste a public link." : ""), { show: Boolean(problem) || (missing && this.touched) })
    this.paintPreviews(rule)
  }

  get chosenFile() {
    return this.hasFileTarget ? this.fileTarget.files[0] : null
  }

  get typedUrl() {
    return this.hasUrlTarget ? this.urlTarget.value.trim() : ""
  }

  get hasMedia() {
    return Boolean(this.chosenFile || this.typedUrl || this.existingSrcValue)
  }

  problem(rule) {
    const file = this.chosenFile
    if (file) {
      const extension = file.name.split(".").pop().toLowerCase()
      const typeOk = rule.content_types.includes(file.type) || (file.type === "" && rule.extensions.includes(extension))
      if (!typeOk) return `${rule.label} must be ${rule.accepts}.`
      if (file.size > rule.max_bytes) return `${rule.label} must be ${this.megabytes(rule.max_bytes)}MB or smaller.`
      return ""
    }

    const typed = this.typedUrl
    if (!typed) return ""
    let uri
    try {
      uri = new URL(typed)
    } catch (_error) {
      return "That is not a valid link."
    }
    if (uri.protocol !== "https:") return "The link must be a public https address."
    const extension = uri.pathname.split(".").pop().toLowerCase()
    if (!rule.extensions.includes(extension)) return `The link must point to a ${rule.accepts} file (ending in .${rule.extensions[0]}).`
    return ""
  }

  setProblem(message, { show = true } = {}) {
    if (this.hasErrorTarget) {
      this.errorTarget.textContent = show ? message : ""
      this.errorTarget.classList.toggle("hidden", !(show && message))
    }
    const targets = [ this.hasFileTarget && this.fileTarget, this.hasUrlTarget && this.urlTarget ].filter(Boolean)
    targets.forEach((input) => input.setCustomValidity(message))
    this.element.dataset.mediaInvalid = message ? "true" : "false"
  }

  paintPreviews(rule) {
    this.releaseObjectUrl()
    const state = rule ? this.previewState() : null
    this.previewTargets.forEach((target) => this.paint(target, state))
    this.dispatch("changed", { detail: { format: rule ? this.format : null, ...state } })
  }

  previewState() {
    const file = this.chosenFile
    if (file) {
      this.objectUrl = this.format === "IMAGE" ? URL.createObjectURL(file) : null
      return { src: this.objectUrl, filename: file.name }
    }
    if (this.typedUrl) return { src: this.typedUrl, filename: this.typedUrl.split("/").pop() }
    if (this.existingSrcValue) return { src: this.existingSrcValue, filename: this.existingNameValue }
    return { src: null, filename: null }
  }

  paint(target, state) {
    target.replaceChildren()
    target.classList.toggle("hidden", !state)
    if (!state) return

    if (this.format === "IMAGE" && state.src) {
      const image = document.createElement("img")
      image.src = state.src
      image.alt = state.filename || "Header image"
      image.className = "max-h-56 w-full rounded-md object-cover"
      image.addEventListener("error", () => this.placeholder(target, state), { once: true })
      target.appendChild(image)
      return
    }
    this.placeholder(target, state)
  }

  placeholder(target, state) {
    target.replaceChildren()
    const box = document.createElement("div")
    box.className = "flex aspect-video w-full flex-col items-center justify-center gap-1 rounded-md bg-[#dfe5e7] px-2 text-[#6b7a80]"
    box.setAttribute("data-media-placeholder", this.format.toLowerCase())
    box.innerHTML = ICONS[this.format]
    const caption = document.createElement("span")
    caption.className = "max-w-full truncate text-[11px]"
    caption.textContent = state.filename || `${this.rule.label} header`
    box.appendChild(caption)
    target.appendChild(box)
  }

  megabytes(bytes) {
    return Math.round(bytes / (1024 * 1024))
  }

  releaseObjectUrl() {
    if (this.objectUrl) URL.revokeObjectURL(this.objectUrl)
    this.objectUrl = null
  }
}
