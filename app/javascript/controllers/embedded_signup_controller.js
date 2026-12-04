import { Controller } from "@hotwired/stimulus"

const SDK_URL = "https://connect.facebook.net/en_US/sdk.js"
const SDK_ELEMENT_ID = "facebook-jssdk"

const FINISH_WAIT_MS = 30000

export default class extends Controller {
  static targets = ["button", "status"]
  static values = {
    appId: String,
    configId: String,
    version: { type: String, default: "v26.0" }
  }

  connect() {
    this.code = null
    this.session = null
    this.submitted = false
    this.onMetaMessage = (event) => this.receive(event)
    window.addEventListener("message", this.onMetaMessage)
    this.prepareSdk()
  }

  disconnect() {
    window.removeEventListener("message", this.onMetaMessage)
    this.clearWait()
  }

  start() {
    this.code = null
    this.session = null
    this.submitted = false
    this.clearWait()
    this.report("Opening the Meta signup window…")

    return this.prepareSdk().then(() => {
      window.FB.login((response) => this.loginFinished(response), {
        config_id: this.configIdValue,
        response_type: "code",
        override_default_response_type: true,
        extras: { setup: {}, sessionInfoVersion: "3" }
      })
    }).catch(() => {
      this.report("Could not load the Facebook signup window", { error: true })
    })
  }

  // Meta reports the new account ids in a window message and the one-time code in the
  // login callback. Either can arrive first, so each is kept until the other shows up.
  loginFinished(response) {
    const code = response && response.authResponse && response.authResponse.code
    if (!code) {
      this.report("The Meta signup was closed before it finished. Choose Connect with Meta to try again.", { error: true })
      return
    }

    this.code = code
    this.submitWhenReady()
  }

  receive(event) {
    if (!event.origin.endsWith("facebook.com")) return

    let data
    try {
      data = JSON.parse(event.data)
    } catch (_error) {
      return
    }
    if (!data || data.type !== "WA_EMBEDDED_SIGNUP") return
    if (data.event === "CANCEL") {
      this.code = null
      this.session = null
      this.clearWait()
      this.report("The Meta signup was cancelled. Choose Connect with Meta to try again.", { error: true })
      return
    }
    if (data.event === "FINISH") {
      const info = data.data || {}
      const waba_id = info.waba_id
      const phone_number_id = info.phone_number_id
      if (!waba_id || !phone_number_id) {
        this.report("Meta did not return the WhatsApp account and phone number. Try again.", { error: true })
        return
      }
      this.session = { waba_id, phone_number_id }
      this.submitWhenReady()
    }
  }

  submitWhenReady() {
    if (this.submitted) return

    if (!this.code || !this.session) {
      this.report("Waiting for Meta to finish the signup…")
      this.waitForMeta()
      return
    }

    this.submitted = true
    this.clearWait()
    this.report("Connecting your WhatsApp account…")
    this.submit(this.session.waba_id, this.session.phone_number_id)
  }

  waitForMeta() {
    this.clearWait()
    this.waitTimer = setTimeout(() => {
      if (this.submitted) return
      this.report("Meta did not finish the signup. Choose Connect with Meta to try again.", { error: true })
    }, FINISH_WAIT_MS)
    if (this.waitTimer && this.waitTimer.unref) this.waitTimer.unref()
  }

  clearWait() {
    if (this.waitTimer) clearTimeout(this.waitTimer)
    this.waitTimer = null
  }

  report(message, { error = false } = {}) {
    this.element.dataset.signupStatus = message
    if (error) {
      this.element.dataset.signupError = message
    } else {
      delete this.element.dataset.signupError
    }
    if (!this.hasStatusTarget) return

    this.statusTarget.textContent = message
    this.statusTarget.classList.remove("hidden")
    this.statusTarget.classList.toggle("text-[#9f2d2d]", error)
  }

  submit(wabaId, phoneNumberId) {
    const token = document.querySelector('meta[name="csrf-token"]').content
    const form = document.createElement("form")
    form.method = "post"
    form.action = "/settings/embedded_signup"
    const fields = {
      authenticity_token: token,
      code: this.code,
      waba_id: wabaId,
      phone_number_id: phoneNumberId
    }
    Object.entries(fields).forEach(([name, value]) => {
      const input = document.createElement("input")
      input.type = "hidden"
      input.name = name
      input.value = value
      form.appendChild(input)
    })
    document.body.appendChild(form)
    form.submit()
  }

  prepareSdk() {
    if (this.sdkReady) return this.sdkReady

    this.sdkReady = new Promise((resolve, reject) => {
      const boot = () => {
        window.FB.init({
          appId: this.appIdValue,
          autoLogAppEvents: true,
          xfbml: false,
          version: this.versionValue || "v26.0"
        })
        resolve()
      }

      if (window.FB) {
        boot()
        return
      }

      window.fbAsyncInit = boot
      if (document.getElementById(SDK_ELEMENT_ID)) return

      const script = document.createElement("script")
      script.id = SDK_ELEMENT_ID
      script.async = true
      script.defer = true
      script.crossOrigin = "anonymous"
      script.src = SDK_URL
      script.onerror = () => reject(new Error("Facebook SDK failed to load"))
      document.head.appendChild(script)
    })

    return this.sdkReady
  }
}
