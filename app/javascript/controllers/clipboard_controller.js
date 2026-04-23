import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["source", "button"]

  async copy() {
    const text = this.sourceTarget.textContent.trim()
    try {
      await navigator.clipboard.writeText(text)
      this.flashCopied()
    } catch (err) {
      this.selectText()
    }
  }

  flashCopied() {
    if (!this.hasButtonTarget) return
    const btn = this.buttonTarget
    const original = btn.textContent
    btn.textContent = "Copied!"
    btn.classList.add("bg-green-50", "border-green-300", "text-green-700")
    setTimeout(() => {
      btn.textContent = original
      btn.classList.remove("bg-green-50", "border-green-300", "text-green-700")
    }, 1500)
  }

  selectText() {
    const range = document.createRange()
    range.selectNode(this.sourceTarget)
    const selection = window.getSelection()
    selection.removeAllRanges()
    selection.addRange(range)
  }
}
