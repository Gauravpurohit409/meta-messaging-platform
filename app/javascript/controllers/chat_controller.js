import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = [ "thread", "pane" ]

  select(event) {
    const number = event.currentTarget.dataset.number
    this.threadTargets.forEach((thread) => {
      const active = thread.dataset.number === number
      thread.classList.toggle("bg-[#e7f6ee]", active)
      thread.setAttribute("aria-current", active ? "true" : "false")
    })
    this.paneTargets.forEach((pane) => {
      pane.classList.toggle("hidden", pane.dataset.number !== number)
    })
  }
}
