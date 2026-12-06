package PACKAGE_NAME

import android.Manifest
import android.annotation.SuppressLint
import android.annotation.TargetApi
import android.bluetooth.BluetoothAdapter
import android.bluetooth.BluetoothDevice
import android.bluetooth.BluetoothHidDevice
import android.bluetooth.BluetoothHidDeviceAppSdpSettings
import android.bluetooth.BluetoothManager
import android.bluetooth.BluetoothProfile
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.content.pm.PackageManager
import android.hardware.ConsumerIrManager
import android.hardware.Sensor
import android.hardware.SensorEvent
import android.hardware.SensorEventListener
import android.hardware.SensorManager
import android.hardware.camera2.CameraManager
import android.media.AudioManager
import android.net.ConnectivityManager
import android.net.wifi.WifiManager
import android.os.VibrationEffect
import android.os.Vibrator
import java.net.Inet4Address
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.provider.Settings
import android.view.KeyEvent
import android.view.WindowManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.util.concurrent.Executors

class MainActivity : FlutterActivity() {
    private val main = Handler(Looper.getMainLooper())
    private val irExecutor = Executors.newSingleThreadExecutor()
    private var hidHelper: HidHelper? = null
    private var mcLock: WifiManager.MulticastLock? = null
    private var keysChannel: MethodChannel? = null
    private var catchVolume = false

    // «Встряхни»: резкое движение телефона → событие в приложение.
    private var shakeOn = false
    private var lastShake = 0L
    private val shakeListener = object : SensorEventListener {
        override fun onSensorChanged(event: SensorEvent?) {
            val e = event ?: return
            val x = e.values[0]
            val y = e.values[1]
            val z = e.values[2]
            val g = Math.sqrt((x * x + y * y + z * z).toDouble()) / SensorManager.GRAVITY_EARTH
            val now = System.currentTimeMillis()
            if (g > 2.5 && now - lastShake > 1200) {
                lastShake = now
                keysChannel?.invokeMethod("shake", null)
            }
        }

        override fun onAccuracyChanged(sensor: Sensor?, accuracy: Int) {}
    }

    private fun listenShake(on: Boolean) {
        val sm = getSystemService(Context.SENSOR_SERVICE) as? SensorManager ?: return
        if (on) {
            val acc = sm.getDefaultSensor(Sensor.TYPE_ACCELEROMETER) ?: return
            sm.registerListener(shakeListener, acc, SensorManager.SENSOR_DELAY_GAME)
        } else {
            sm.unregisterListener(shakeListener)
        }
    }

    override fun onPause() {
        super.onPause()
        if (shakeOn) listenShake(false)
    }

    override fun onResume() {
        super.onResume()
        if (shakeOn) listenShake(true)
    }

    // Боковые кнопки громкости телефона управляют громкостью техники (пока открыт пульт).
    override fun dispatchKeyEvent(event: KeyEvent): Boolean {
        val code = event.keyCode
        if (catchVolume && (code == KeyEvent.KEYCODE_VOLUME_UP || code == KeyEvent.KEYCODE_VOLUME_DOWN)) {
            if (event.action == KeyEvent.ACTION_DOWN) {
                keysChannel?.invokeMethod("volume", if (code == KeyEvent.KEYCODE_VOLUME_UP) 1 else -1)
            }
            return true
        }
        return super.dispatchKeyEvent(event)
    }

    private fun irManager(): ConsumerIrManager? {
        return try {
            getSystemService(Context.CONSUMER_IR_SERVICE) as? ConsumerIrManager
        } catch (e: Exception) {
            null
        }
    }

    private fun helper(): HidHelper? {
        if (Build.VERSION.SDK_INT < 28) return null
        var h = hidHelper
        if (h == null) {
            h = HidHelper(applicationContext)
            hidHelper = h
        }
        return h
    }

    private fun neededPermissions(): Array<String> {
        return if (Build.VERSION.SDK_INT >= 31) {
            arrayOf(
                Manifest.permission.BLUETOOTH_CONNECT,
                Manifest.permission.BLUETOOTH_SCAN,
                Manifest.permission.BLUETOOTH_ADVERTISE
            )
        } else {
            arrayOf(Manifest.permission.ACCESS_FINE_LOCATION)
        }
    }

    private fun hasPermissions(): Boolean {
        if (Build.VERSION.SDK_INT < 23) return true
        return neededPermissions().all { checkSelfPermission(it) == PackageManager.PERMISSION_GRANTED }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val messenger = flutterEngine.dartExecutor.binaryMessenger

        MethodChannel(messenger, "pult/ir").setMethodCallHandler { call, result ->
            when (call.method) {
                "hasIr" -> {
                    val ir = irManager()
                    result.success(ir != null && ir.hasIrEmitter())
                }
                "quickSet" -> {
                    val name = call.argument<String>("name") ?: "Пульт"
                    val kind = call.argument<String>("kind") ?: "tv"
                    val codes = call.argument<List<*>>("codes") ?: emptyList<Any>()
                    QuickPower.save(this, name, kind, codes)
                    result.success(true)
                }
                "quickName" -> result.success(QuickPower.name(this))
                "addTile" -> result.success(QuickPower.requestTile(this))
                "addWidget" -> result.success(QuickPower.requestWidget(this))
                "transmit" -> {
                    val ir = irManager()
                    val freq = call.argument<Int>("freq") ?: 38000
                    val pattern = call.argument<List<Int>>("pattern") ?: emptyList()
                    if (ir == null || !ir.hasIrEmitter()) {
                        result.error("NO_IR", "No IR emitter", null)
                    } else {
                        irExecutor.execute {
                            try {
                                ir.transmit(freq, pattern.toIntArray())
                                main.post { result.success(true) }
                            } catch (e: Exception) {
                                main.post { result.error("IR", e.message, null) }
                            }
                        }
                    }
                }
                else -> result.notImplemented()
            }
        }

        val keys = MethodChannel(messenger, "pult/keys")
        keysChannel = keys
        keys.setMethodCallHandler { call, result ->
            when (call.method) {
                "volumeKeys" -> {
                    catchVolume = call.argument<Boolean>("on") ?: false
                    result.success(true)
                }
                "shake" -> {
                    val on = call.argument<Boolean>("on") ?: false
                    if (on != shakeOn) {
                        shakeOn = on
                        listenShake(on)
                    }
                    result.success(true)
                }
                else -> result.notImplemented()
            }
        }

        MethodChannel(messenger, "pult/net").setMethodCallHandler { call, result ->
            when (call.method) {
                "multicast" -> {
                    val on = call.argument<Boolean>("on") ?: false
                    try {
                        if (on) {
                            if (mcLock == null) {
                                val wm = applicationContext.getSystemService(Context.WIFI_SERVICE) as WifiManager
                                val l = wm.createMulticastLock("pult")
                                l.setReferenceCounted(false)
                                l.acquire()
                                mcLock = l
                            }
                        } else {
                            mcLock?.release()
                            mcLock = null
                        }
                    } catch (e: Exception) {
                    }
                    result.success(true)
                }
                "info" -> {
                    val out = ArrayList<Map<String, Any>>()
                    try {
                        if (Build.VERSION.SDK_INT >= 23) {
                            val cm = getSystemService(Context.CONNECTIVITY_SERVICE) as ConnectivityManager
                            for (n in cm.allNetworks) {
                                val lp = cm.getLinkProperties(n) ?: continue
                                val name = lp.interfaceName ?: ""
                                for (la in lp.linkAddresses) {
                                    val a = la.address
                                    if (a is Inet4Address && !a.isLoopbackAddress) {
                                        out.add(mapOf("ip" to (a.hostAddress ?: ""), "prefix" to la.prefixLength, "name" to name))
                                    }
                                }
                            }
                        }
                    } catch (e: Exception) {
                    }
                    result.success(out)
                }
                else -> result.notImplemented()
            }
        }

        MethodChannel(messenger, "pult/screen").setMethodCallHandler { call, result ->
            when (call.method) {
                "vibrate" -> {
                    val ms = (call.argument<Int>("ms") ?: 400).toLong()
                    try {
                        @Suppress("DEPRECATION")
                        val v = getSystemService(Context.VIBRATOR_SERVICE) as Vibrator
                        if (Build.VERSION.SDK_INT >= 26) {
                            v.vibrate(VibrationEffect.createOneShot(ms, VibrationEffect.DEFAULT_AMPLITUDE))
                        } else {
                            @Suppress("DEPRECATION")
                            v.vibrate(ms)
                        }
                    } catch (e: Exception) {
                    }
                    result.success(true)
                }
                "torch" -> {
                    val on = call.argument<Boolean>("on") ?: false
                    var ok = false
                    try {
                        if (Build.VERSION.SDK_INT >= 23) {
                            val cam = getSystemService(Context.CAMERA_SERVICE) as CameraManager
                            for (id in cam.cameraIdList) {
                                val ch = cam.getCameraCharacteristics(id)
                                val flash = ch.get(android.hardware.camera2.CameraCharacteristics.FLASH_INFO_AVAILABLE) ?: false
                                if (flash) {
                                    cam.setTorchMode(id, on)
                                    ok = true
                                    break
                                }
                            }
                        }
                    } catch (e: Exception) {
                    }
                    result.success(ok)
                }
                "mediaVolume" -> {
                    val percent = call.argument<Int>("percent") ?: 70
                    try {
                        val am = getSystemService(Context.AUDIO_SERVICE) as AudioManager
                        val max = am.getStreamMaxVolume(AudioManager.STREAM_MUSIC)
                        am.setStreamVolume(AudioManager.STREAM_MUSIC, max * percent / 100, 0)
                    } catch (e: Exception) {
                    }
                    result.success(true)
                }
                "keepOn" -> {
                    val on = call.argument<Boolean>("on") ?: false
                    if (on) {
                        window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
                    } else {
                        window.clearFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
                    }
                    result.success(true)
                }
                "openCast" -> {
                    val actions = arrayOf(
                        "android.settings.CAST_SETTINGS",
                        "android.settings.WIFI_DISPLAY_SETTINGS",
                        Settings.ACTION_WIRELESS_SETTINGS,
                        Settings.ACTION_SETTINGS
                    )
                    var ok = false
                    for (a in actions) {
                        if (ok) break
                        try {
                            val i = Intent(a)
                            i.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                            startActivity(i)
                            ok = true
                        } catch (e: Exception) {
                        }
                    }
                    result.success(ok)
                }
                "openApp" -> {
                    val pkg = call.argument<String>("package") ?: ""
                    val match = (call.argument<String>("match") ?: "").lowercase()
                    try {
                        var i = packageManager.getLaunchIntentForPackage(pkg)
                        if (i == null && match.isNotEmpty()) {
                            // Ищем среди всех приложений по имени пакета или названию.
                            val q = Intent(Intent.ACTION_MAIN).addCategory(Intent.CATEGORY_LAUNCHER)
                            @Suppress("DEPRECATION")
                            val list = packageManager.queryIntentActivities(q, 0)
                            for (r in list) {
                                val p = r.activityInfo.packageName
                                val label = r.loadLabel(packageManager).toString().lowercase()
                                if (p.lowercase().contains(match) || label.contains(match)) {
                                    i = packageManager.getLaunchIntentForPackage(p)
                                    if (i != null) break
                                }
                            }
                        }
                        if (i != null) {
                            i.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                            startActivity(i)
                            result.success(true)
                        } else {
                            result.success(false)
                        }
                    } catch (e: Exception) {
                        result.success(false)
                    }
                }
                else -> result.notImplemented()
            }
        }

        MethodChannel(messenger, "pult/bt").setMethodCallHandler { call, result ->
            val h = helper()
            when (call.method) {
                "supported" -> result.success(h != null && h.hasAdapter())
                "hasPermissions" -> result.success(hasPermissions())
                "requestPermissions" -> {
                    if (Build.VERSION.SDK_INT >= 23 && !hasPermissions()) {
                        requestPermissions(neededPermissions(), 77)
                    }
                    result.success(hasPermissions())
                }
                "enabled" -> result.success(h != null && h.isEnabled())
                "start" -> {
                    if (h == null) {
                        result.success(false)
                    } else {
                        h.start()
                        result.success(true)
                    }
                }
                "discoverable" -> {
                    try {
                        val intent = Intent(BluetoothAdapter.ACTION_REQUEST_DISCOVERABLE)
                        intent.putExtra(BluetoothAdapter.EXTRA_DISCOVERABLE_DURATION, 120)
                        startActivity(intent)
                        result.success(true)
                    } catch (e: Exception) {
                        result.success(false)
                    }
                }
                "scan" -> {
                    if (h == null) result.success(false) else result.success(h.scan())
                }
                "devices" -> result.success(h?.devices() ?: emptyList<Map<String, Any>>())
                "connect" -> {
                    val address = call.argument<String>("address") ?: ""
                    result.success(h != null && h.connect(address))
                }
                "disconnect" -> {
                    h?.disconnect()
                    result.success(true)
                }
                "state" -> result.success(h?.state() ?: "none")
                "key" -> {
                    val code = call.argument<Int>("code") ?: 0
                    val mod = call.argument<Int>("mod") ?: 0
                    result.success(h != null && h.keyboard(mod, code))
                }
                "consumer" -> {
                    val code = call.argument<Int>("code") ?: 0
                    result.success(h != null && h.consumer(code))
                }
                else -> result.notImplemented()
            }
        }
    }
}

@TargetApi(28)
@SuppressLint("MissingPermission")
class HidHelper(private val ctx: Context) {
    private val adapter: BluetoothAdapter? =
        (ctx.getSystemService(Context.BLUETOOTH_SERVICE) as? BluetoothManager)?.adapter
    private val executor = Executors.newSingleThreadExecutor()
    private var hid: BluetoothHidDevice? = null
    private var registered = false
    private var connecting = false
    private var connected: BluetoothDevice? = null
    private var pending: BluetoothDevice? = null
    private val found = LinkedHashMap<String, BluetoothDevice>()
    private var receiverOn = false

    companion object {
        private val DESCRIPTOR: ByteArray = intArrayOf(
            // Клавиатура (Report ID 1)
            0x05, 0x01, 0x09, 0x06, 0xA1, 0x01, 0x85, 0x01,
            0x05, 0x07, 0x19, 0xE0, 0x29, 0xE7, 0x15, 0x00, 0x25, 0x01,
            0x75, 0x01, 0x95, 0x08, 0x81, 0x02,
            0x95, 0x01, 0x75, 0x08, 0x81, 0x01,
            0x95, 0x06, 0x75, 0x08, 0x15, 0x00, 0x25, 0x65,
            0x05, 0x07, 0x19, 0x00, 0x29, 0x65, 0x81, 0x00,
            0xC0,
            // Мультимедиа-кнопки (Report ID 2)
            0x05, 0x0C, 0x09, 0x01, 0xA1, 0x01, 0x85, 0x02,
            0x15, 0x00, 0x26, 0xFF, 0x03, 0x19, 0x00, 0x2A, 0xFF, 0x03,
            0x75, 0x10, 0x95, 0x01, 0x81, 0x00,
            0xC0
        ).map { it.toByte() }.toByteArray()
    }

    private val callback = object : BluetoothHidDevice.Callback() {
        override fun onAppStatusChanged(pluggedDevice: BluetoothDevice?, registered: Boolean) {
            this@HidHelper.registered = registered
            val p = pending
            if (registered && p != null) {
                pending = null
                hid?.connect(p)
            }
        }

        override fun onConnectionStateChanged(device: BluetoothDevice?, state: Int) {
            if (device == null) return
            when (state) {
                BluetoothProfile.STATE_CONNECTED -> {
                    connected = device
                    connecting = false
                }
                BluetoothProfile.STATE_CONNECTING -> connecting = true
                BluetoothProfile.STATE_DISCONNECTED -> {
                    if (connected?.address == device.address) connected = null
                    connecting = false
                }
            }
        }

        override fun onGetReport(device: BluetoothDevice?, type: Byte, id: Byte, bufferSize: Int) {
            if (device == null) return
            val size = if (id.toInt() == 1) 8 else 2
            hid?.replyReport(device, type, id, ByteArray(size))
        }
    }

    private val receiver = object : BroadcastReceiver() {
        override fun onReceive(context: Context?, intent: Intent?) {
            if (intent?.action == BluetoothDevice.ACTION_FOUND) {
                @Suppress("DEPRECATION")
                val d: BluetoothDevice? = intent.getParcelableExtra(BluetoothDevice.EXTRA_DEVICE)
                if (d != null) found[d.address] = d
            }
        }
    }

    fun hasAdapter(): Boolean = adapter != null

    fun isEnabled(): Boolean = adapter?.isEnabled == true

    fun start() {
        val a = adapter ?: return
        if (hid != null) {
            if (!registered) register()
            return
        }
        a.getProfileProxy(ctx, object : BluetoothProfile.ServiceListener {
            override fun onServiceConnected(profile: Int, proxy: BluetoothProfile?) {
                if (profile == BluetoothProfile.HID_DEVICE && proxy is BluetoothHidDevice) {
                    hid = proxy
                    register()
                }
            }

            override fun onServiceDisconnected(profile: Int) {
                hid = null
                registered = false
            }
        }, BluetoothProfile.HID_DEVICE)
    }

    private fun register() {
        val h = hid ?: return
        try {
            val sdp = BluetoothHidDeviceAppSdpSettings(
                "Pult", "Phone remote", "Pult",
                BluetoothHidDevice.SUBCLASS1_COMBO, DESCRIPTOR
            )
            h.registerApp(sdp, null, null, executor, callback)
        } catch (e: Exception) {
        }
    }

    fun scan(): Boolean {
        val a = adapter ?: return false
        return try {
            if (!receiverOn) {
                val filter = IntentFilter(BluetoothDevice.ACTION_FOUND)
                if (Build.VERSION.SDK_INT >= 33) {
                    ctx.registerReceiver(receiver, filter, Context.RECEIVER_EXPORTED)
                } else {
                    ctx.registerReceiver(receiver, filter)
                }
                receiverOn = true
            }
            if (a.isDiscovering) a.cancelDiscovery()
            a.startDiscovery()
        } catch (e: Exception) {
            false
        }
    }

    fun devices(): List<Map<String, Any>> {
        val a = adapter ?: return emptyList()
        val out = ArrayList<Map<String, Any>>()
        val seen = HashSet<String>()
        try {
            for (d in a.bondedDevices ?: emptySet()) {
                seen.add(d.address)
                out.add(mapOf("name" to (d.name ?: d.address), "address" to d.address, "bonded" to true))
            }
            for (d in found.values) {
                if (seen.contains(d.address)) continue
                val n = d.name ?: continue
                out.add(mapOf("name" to n, "address" to d.address, "bonded" to false))
            }
        } catch (e: Exception) {
        }
        return out
    }

    fun connect(address: String): Boolean {
        val a = adapter ?: return false
        return try {
            if (a.isDiscovering) a.cancelDiscovery()
            val d = a.getRemoteDevice(address)
            if (d.bondState != BluetoothDevice.BOND_BONDED) d.createBond()
            val h = hid
            if (h == null || !registered) {
                pending = d
                start()
                true
            } else {
                h.connect(d)
            }
        } catch (e: Exception) {
            false
        }
    }

    fun disconnect() {
        val d = connected ?: return
        try {
            hid?.disconnect(d)
        } catch (e: Exception) {
        }
    }

    fun state(): String {
        val d = connected
        if (d != null) return "connected:" + (d.name ?: d.address)
        if (connecting) return "connecting"
        if (registered) return "ready"
        return "none"
    }

    private fun send(id: Int, data: ByteArray): Boolean {
        val h = hid ?: return false
        val d = connected ?: return false
        return try {
            h.sendReport(d, id, data)
        } catch (e: Exception) {
            false
        }
    }

    fun keyboard(mod: Int, code: Int): Boolean {
        val down = byteArrayOf(mod.toByte(), 0, code.toByte(), 0, 0, 0, 0, 0)
        val ok = send(1, down)
        Thread.sleep(30)
        send(1, ByteArray(8))
        return ok
    }

    fun consumer(code: Int): Boolean {
        val down = byteArrayOf((code and 0xFF).toByte(), ((code shr 8) and 0xFF).toByte())
        val ok = send(2, down)
        Thread.sleep(30)
        send(2, ByteArray(2))
        return ok
    }
}
