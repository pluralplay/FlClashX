package com.follow.clashx

import android.app.Application
import android.content.Context
import com.follow.clashx.common.GlobalState
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.launch

class FlClashApplication : Application() {
    override fun attachBaseContext(base: Context?) {
        super.attachBaseContext(base)
        GlobalState.init(this)
    }

    override fun onCreate() {
        super.onCreate()
        // On the main thread, as the widget's own onUpdate is, so renders keep their order.
        GlobalState.launch(Dispatchers.Main) {
            ServiceState.runState.collect { VpnWidget.render(this@FlClashApplication, it) }
        }
    }
}
