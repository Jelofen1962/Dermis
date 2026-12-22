package com.jelofen.dermis

import android.app.Activity
import android.net.Uri
import android.os.Handler
import android.os.Looper
import android.view.View
import android.view.ViewGroup
import android.webkit.RenderProcessGoneDetail
import android.webkit.WebResourceError
import android.webkit.WebResourceRequest
import android.webkit.WebResourceResponse
import android.webkit.WebView
import android.webkit.WebViewClient
import io.flutter.plugin.common.MethodChannel
import org.json.JSONArray
import org.json.JSONObject
import java.io.ByteArrayInputStream

// One hidden WebView reads Digikala's public search page, one search at a time.
class DigikalaPage(private val activity: Activity) {
    private val main = Handler(Looper.getMainLooper())
    private var web: WebView? = null
    private var waiting: MethodChannel.Result? = null
    private var run = 0
    private val release = Runnable { destroy() }
    private val heavy = Regex(".*\\.(png|jpe?g|webp|gif|woff2?|ttf|mp4|webm)$")

    fun search(query: String, result: MethodChannel.Result) {
        if (waiting != null) {
            result.error("busy", null, null)
            return
        }
        main.removeCallbacks(release)
        waiting = result
        val id = ++run
        try {
            val view = web ?: create().also { web = it }
            view.onResume()
            view.loadUrl(
                Uri.Builder().scheme("https").authority("www.digikala.com")
                    .path("/search/").appendQueryParameter("q", query).build().toString()
            )
            main.postDelayed({ poll(id, query, 0, 0) }, 1000)
        } catch (e: Exception) {
            finish(null)
        }
    }

    fun close() {
        finish(null)
        main.removeCallbacks(release)
        destroy()
    }

    private fun poll(id: Int, query: String, tries: Int, last: Int) {
        val view = web
        if (id != run || view == null) return
        view.evaluateJavascript("($SCRIPT)(${JSONObject.quote(query)})") { value ->
            if (id != run) return@evaluateJavascript
            val count = try { JSONArray(value).length() } catch (e: Exception) { 0 }
            val settled = count >= 20 || (count > 0 && count == last && tries >= 4)
            if (settled || tries >= 25) {
                finish(if (count > 0) value else null)
            } else {
                main.postDelayed({ poll(id, query, tries + 1, count) }, 800)
            }
        }
    }

    private fun finish(json: String?) {
        val result = waiting ?: return
        waiting = null
        run++
        web?.stopLoading()
        web?.onPause()
        if (json == null) result.error("unavailable", null, null) else result.success(json)
        main.postDelayed(release, 60_000)
    }

    private fun destroy() {
        val view = web ?: return
        web = null
        (view.parent as? ViewGroup)?.removeView(view)
        view.destroy()
    }

    private fun ours(host: String?) =
        host == "digikala.com" || host?.endsWith(".digikala.com") == true

    private fun create(): WebView {
        val view = WebView(activity)
        view.settings.javaScriptEnabled = true
        view.settings.domStorageEnabled = true
        view.settings.blockNetworkImage = true
        view.settings.allowFileAccess = false
        view.settings.allowContentAccess = false
        view.isFocusable = false
        view.importantForAccessibility = View.IMPORTANT_FOR_ACCESSIBILITY_NO_HIDE_DESCENDANTS
        view.webViewClient = object : WebViewClient() {
            override fun shouldOverrideUrlLoading(v: WebView, request: WebResourceRequest) =
                request.url.scheme != "https" || !ours(request.url.host)

            // Skip trackers, fonts, pictures and media.
            override fun shouldInterceptRequest(v: WebView, request: WebResourceRequest): WebResourceResponse? {
                val path = request.url.path?.lowercase() ?: ""
                if (ours(request.url.host) && !heavy.matches(path)) return null
                return WebResourceResponse("text/plain", "utf-8", ByteArrayInputStream(ByteArray(0)))
            }

            override fun onReceivedError(v: WebView, request: WebResourceRequest, error: WebResourceError) {
                if (request.isForMainFrame) finish(null)
            }

            override fun onRenderProcessGone(v: WebView, detail: RenderProcessGoneDetail): Boolean {
                finish(null)
                destroy()
                return true
            }
        }
        // It needs a real size for lazy lists, so it sits far off screen.
        val density = activity.resources.displayMetrics.density
        view.translationX = 100_000f
        activity.addContentView(view, ViewGroup.LayoutParams((412 * density).toInt(), (900 * density).toInt()))
        return view
    }

    companion object {
        private val SCRIPT = """
            function (q) {
              if (new URLSearchParams(location.search).get('q') !== q) return [];
              var out = [], seen = {};
              document.querySelectorAll('a[href*="/product/dkp-"]').forEach(function (a) {
                var m = a.getAttribute('href').match(/dkp-(\d+)/);
                if (!m || seen[m[1]] || out.length >= 20) return;
                var image = Array.from(a.querySelectorAll('img,source')).map(function (e) {
                  return (e.getAttribute('data-src') || e.getAttribute('srcset') ||
                    e.getAttribute('src') || '').split(' ')[0];
                }).find(function (s) { return s.indexOf('digikala-products') >= 0; });
                var h = a.querySelector('h3'), alt = a.querySelector('img[alt]');
                var title = ((h && h.textContent) || (alt && alt.alt) || '').trim();
                if (!title) return;
                seen[m[1]] = true;
                out.push({ id: Number(m[1]), title: title, image: image || null });
              });
              window.scrollBy(0, window.innerHeight);
              return out;
            }
        """.trimIndent()
    }
}
