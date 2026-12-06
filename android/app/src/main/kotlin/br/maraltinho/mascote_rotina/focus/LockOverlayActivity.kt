package br.maraltinho.mascote_rotina.focus

import android.app.Activity
import android.app.AlertDialog
import android.content.Intent
import android.graphics.Color
import android.graphics.drawable.GradientDrawable
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.view.Gravity
import android.view.View
import android.view.ViewGroup
import android.view.WindowManager
import android.widget.Button
import android.widget.FrameLayout
import android.widget.LinearLayout
import android.widget.ProgressBar
import android.widget.TextView
import android.widget.Toast
import br.maraltinho.mascote_rotina.MainActivity

/**
 * Tela cheia que cobre o app bloqueado. Não mostra o nome do app nem cobra:
 * oferece continuar lendo, um passe de 5 minutos ou encerrar a sessão.
 */
class LockOverlayActivity : Activity() {

    private val handler = Handler(Looper.getMainLooper())
    private lateinit var title: TextView
    private lateinit var progress: ProgressBar
    private lateinit var emergencyButton: Button
    private var emergencySeconds = 0

    private val tick = object : Runnable {
        override fun run() {
            if (!FocusState.running || FocusState.remaining <= 0) {
                closeOverlay()
                return
            }
            render()
            handler.postDelayed(this, 500L)
        }
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.LOLLIPOP) {
            window.statusBarColor = BG
            window.navigationBarColor = BG
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            window.decorView.systemUiVisibility =
                View.SYSTEM_UI_FLAG_LIGHT_STATUS_BAR
        }
        setContentView(buildContent())
        FocusState.overlayVisible = true
        render()
        handler.postDelayed(tick, 500L)
    }

    override fun onDestroy() {
        handler.removeCallbacks(tick)
        FocusState.overlayVisible = false
        super.onDestroy()
    }

    @Suppress("DEPRECATION")
    override fun onBackPressed() {
        // Sem escapatória por engano: as saídas são os botões.
    }

    private fun closeOverlay() {
        FocusState.overlayVisible = false
        finish()
    }

    private fun render() {
        val remaining = FocusState.remaining.coerceAtLeast(0)
        val goal = FocusState.goalPages.coerceAtLeast(1)
        val done = (goal - remaining).coerceIn(0, goal)
        title.text = if (remaining == 1) {
            "Falta 1 página"
        } else {
            "Faltam $remaining páginas"
        }
        progress.max = goal
        progress.progress = done
        if (emergencySeconds > 0) {
            emergencyButton.text = "Aguarde ${emergencySeconds}s"
        } else {
            emergencyButton.text = "Preciso de 5 minutos"
        }
    }

    private fun buildContent(): View {
        val root = FrameLayout(this).apply { setBackgroundColor(BG) }
        val column = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            gravity = Gravity.CENTER_HORIZONTAL
            setPadding(dp(28), dp(24), dp(28), dp(24))
        }
        val params = FrameLayout.LayoutParams(
            ViewGroup.LayoutParams.MATCH_PARENT,
            ViewGroup.LayoutParams.WRAP_CONTENT,
        ).apply { gravity = Gravity.CENTER }
        root.addView(column, params)

        column.addView(
            CapiView(this),
            LinearLayout.LayoutParams(dp(148), dp(148)),
        )

        column.addView(
            TextView(this).apply {
                text = "Modo foco"
                setTextColor(ACCENT)
                textSize = 13f
                letterSpacing = 0.12f
                gravity = Gravity.CENTER
            },
            margin(top = 18),
        )

        title = TextView(this).apply {
            text = "Faltam 20 páginas"
            setTextColor(INK)
            textSize = 30f
            gravity = Gravity.CENTER
        }
        column.addView(title, margin(top = 8))

        column.addView(
            TextView(this).apply {
                text = "para liberar os apps"
                setTextColor(INK_SOFT)
                textSize = 16f
                gravity = Gravity.CENTER
            },
            margin(top = 4),
        )

        progress = ProgressBar(
            this,
            null,
            android.R.attr.progressBarStyleHorizontal,
        ).apply {
            max = 20
            progress = 0
            progressTintList =
                android.content.res.ColorStateList.valueOf(ACCENT)
            progressBackgroundTintList =
                android.content.res.ColorStateList.valueOf(LINE)
        }
        column.addView(
            progress,
            LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT,
                dp(8),
            ).apply { topMargin = dp(26) },
        )

        column.addView(
            TextView(this).apply {
                text = "O Capi está segurando as distrações. Volte para a leitura."
                setTextColor(INK_SOFT)
                textSize = 14f
                gravity = Gravity.CENTER
            },
            margin(top = 14),
        )

        val continueButton = Button(this).apply {
            text = "Continuar lendo"
            isAllCaps = false
            textSize = 16f
            setTextColor(Color.WHITE)
            background = rounded(ACCENT, 18f)
            stateListAnimator = null
            setOnClickListener {
                FocusState.overlayVisible = false
                startActivity(
                    Intent(this@LockOverlayActivity, MainActivity::class.java)
                        .addFlags(
                            Intent.FLAG_ACTIVITY_NEW_TASK or
                                Intent.FLAG_ACTIVITY_CLEAR_TOP,
                        ),
                )
                finish()
            }
        }
        column.addView(
            continueButton,
            LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT,
                dp(56),
            ).apply { topMargin = dp(28) },
        )

        emergencyButton = Button(this).apply {
            text = "Preciso de 5 minutos"
            isAllCaps = false
            textSize = 15f
            setTextColor(ACCENT)
            background = roundedOutline(ACCENT, 18f)
            stateListAnimator = null
            setOnClickListener { startEmergency() }
        }
        column.addView(
            emergencyButton,
            LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT,
                dp(52),
            ).apply { topMargin = dp(10) },
        )

        column.addView(
            TextView(this).apply {
                text = "Encerrar sessão"
                setTextColor(DANGER)
                textSize = 14f
                gravity = Gravity.CENTER
                setPadding(dp(12), dp(14), dp(12), dp(14))
                setOnClickListener { confirmStop() }
            },
            LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.WRAP_CONTENT,
                ViewGroup.LayoutParams.WRAP_CONTENT,
            ).apply { topMargin = dp(10) },
        )

        return root
    }

    private fun startEmergency() {
        if (emergencySeconds > 0) return
        emergencySeconds = 60
        emergencyButton.isEnabled = false
        render()
        val counter = object : Runnable {
            override fun run() {
                if (emergencySeconds <= 0) {
                    emergencyButton.isEnabled = true
                    grantEmergency()
                    return
                }
                emergencySeconds -= 1
                render()
                handler.postDelayed(this, 1_000L)
            }
        }
        handler.postDelayed(counter, 1_000L)
    }

    private fun grantEmergency() {
        val granted = FocusState.grantEmergency(this, 5)
        if (!granted) {
            Toast.makeText(
                this,
                "Dois passes por dia já foram usados.",
                Toast.LENGTH_LONG,
            ).show()
            emergencySeconds = 0
            render()
            return
        }
        startService(
            Intent(this, FocusBlockerService::class.java).apply {
                action = FocusBlockerService.ACTION_UPDATE
                putExtra("remaining", FocusState.remaining)
            },
        )
        closeOverlay()
    }

    private fun confirmStop() {
        AlertDialog.Builder(this)
            .setTitle("Encerrar sessão?")
            .setMessage(
                "Faltam ${FocusState.remaining} páginas para a meta. " +
                    "A sessão fica registrada como incompleta.",
            )
            .setNegativeButton("Continuar lendo", null)
            .setPositiveButton("Encerrar") { _, _ ->
                startService(FocusBlockerService.stopIntent(this))
                closeOverlay()
            }
            .show()
    }

    private fun rounded(color: Int, radius: Float): GradientDrawable =
        GradientDrawable().apply {
            setColor(color)
            cornerRadius = dp(radius.toInt()).toFloat()
        }

    private fun roundedOutline(color: Int, radius: Float): GradientDrawable =
        GradientDrawable().apply {
            setColor(Color.TRANSPARENT)
            setStroke(dp(2), color)
            cornerRadius = dp(radius.toInt()).toFloat()
        }

    private fun dp(value: Int): Int =
        (value * resources.displayMetrics.density).toInt()

    private fun margin(top: Int): LinearLayout.LayoutParams =
        LinearLayout.LayoutParams(
            ViewGroup.LayoutParams.WRAP_CONTENT,
            ViewGroup.LayoutParams.WRAP_CONTENT,
        ).apply { topMargin = dp(top) }

    companion object {
        private const val BG = 0xFFFBF6EE.toInt()
        private const val INK = 0xFF2A1F1A.toInt()
        private const val INK_SOFT = 0xFF6B5A4E.toInt()
        private const val LINE = 0xFFE7DCCB.toInt()
        private const val ACCENT = 0xFF2F6F6A.toInt()
        private const val DANGER = 0xFFA6462F.toInt()
    }
}
