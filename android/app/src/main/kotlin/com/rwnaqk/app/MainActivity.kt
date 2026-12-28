package com.rwnaqk.app

import android.app.NotificationChannel
import android.app.NotificationManager
import android.content.ActivityNotFoundException
import android.content.Intent
import android.content.pm.PackageManager
import android.location.Geocoder
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.provider.Settings
import androidx.activity.enableEdgeToEdge
import com.google.android.libraries.places.api.Places
import com.google.android.libraries.places.api.model.Place
import com.google.android.libraries.places.api.net.FetchPlaceRequest
import com.google.android.libraries.places.api.net.FindAutocompletePredictionsRequest
import com.google.android.libraries.places.api.net.PlacesClient
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.util.Locale
import java.util.concurrent.Executors

class MainActivity : FlutterFragmentActivity() {
    private val placesExecutor = Executors.newSingleThreadExecutor()
    private val mainHandler = Handler(Looper.getMainLooper())
    private var placesClient: PlacesClient? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        enableEdgeToEdge()
        super.onCreate(savedInstanceState)
        createDefaultNotificationChannel()
        initPlacesClient()
    }

    override fun onDestroy() {
        placesExecutor.shutdownNow()
        super.onDestroy()
    }

    private fun initPlacesClient() {
        val appInfo = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            packageManager.getApplicationInfo(
                packageName,
                PackageManager.ApplicationInfoFlags.of(PackageManager.GET_META_DATA.toLong()),
            )
        } else {
            @Suppress("DEPRECATION")
            packageManager.getApplicationInfo(packageName, PackageManager.GET_META_DATA)
        }
        val apiKey = appInfo.metaData?.getString("com.google.android.geo.API_KEY")?.trim().orEmpty()
        if (apiKey.isEmpty()) return

        if (!Places.isInitialized()) {
            Places.initializeWithNewPlacesApiEnabled(applicationContext, apiKey)
        }
        placesClient = Places.createClient(this)
    }

    private fun createDefaultNotificationChannel() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        val manager = getSystemService(NotificationManager::class.java) ?: return
        val channelId = "rwnaqk_notifications_channel"
        if (manager.getNotificationChannel(channelId) != null) return
        val channel = NotificationChannel(
            channelId,
            "إشعارات رونقك",
            NotificationManager.IMPORTANCE_HIGH,
        ).apply {
            description = "إشعارات الطلبات والعروض والتنبيهات العامة"
            enableVibration(true)
        }
        manager.createNotificationChannel(channel)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "com.rwnaqk.app/notification_settings",
        ).setMethodCallHandler { call, result ->
            if (call.method != "openAppNotificationSettings") {
                result.notImplemented()
                return@setMethodCallHandler
            }

            val intent = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS).apply {
                    putExtra(Settings.EXTRA_APP_PACKAGE, packageName)
                }
            } else {
                Intent(
                    Settings.ACTION_APPLICATION_DETAILS_SETTINGS,
                    Uri.fromParts("package", packageName, null),
                )
            }

            try {
                startActivity(intent)
                result.success(null)
            } catch (error: ActivityNotFoundException) {
                result.error(
                    "notification_settings_unavailable",
                    "The system notification settings screen is unavailable.",
                    null,
                )
            }
        }

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "com.rwnaqk.app/places",
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "searchPlaces" -> {
                    val query = call.argument<String>("query")?.trim().orEmpty()
                    val usePaidPlaces = call.argument<Boolean>("usePaidPlaces") ?: true
                    val countries = call.argument<List<String>>("countries")
                        ?.map { it.trim().uppercase(Locale.ROOT) }
                        ?.filter { it.length == 2 }
                        ?.ifEmpty { listOf("YE") }
                        ?: listOf("YE")
                    if (query.length < 2) {
                        result.success(emptyList<Map<String, Any?>>())
                        return@setMethodCallHandler
                    }
                    handleSearchPlaces(query, usePaidPlaces, countries, result)
                }

                "getPlaceDetails" -> {
                    val placeId = call.argument<String>("placeId")?.trim().orEmpty()
                    val fallbackQuery = call.argument<String>("fallbackQuery")?.trim().orEmpty()
                    val usePaidPlaces = call.argument<Boolean>("usePaidPlaces") ?: true
                    handleGetPlaceDetails(placeId, fallbackQuery, usePaidPlaces, result)
                }

                else -> result.notImplemented()
            }
        }
    }

    private fun handleSearchPlaces(
        query: String,
        usePaidPlaces: Boolean,
        countries: List<String>,
        result: MethodChannel.Result,
    ) {
        val client = placesClient
        if (!usePaidPlaces || client == null) {
            geocodeFallbackList(query, result)
            return
        }

        val request = FindAutocompletePredictionsRequest.builder()
            .setQuery(query)
            .setCountries(countries)
            .build()

        client.findAutocompletePredictions(request)
            .addOnSuccessListener { response ->
                val items = response.autocompletePredictions.map { prediction ->
                    mapOf(
                        "title" to prediction.getPrimaryText(null).toString(),
                        "subtitle" to prediction.getSecondaryText(null).toString().ifBlank { "اليمن" },
                        "placeId" to prediction.placeId,
                        "lat" to null,
                        "lng" to null,
                    )
                }
                if (items.isNotEmpty()) {
                    result.success(items)
                } else {
                    geocodeFallbackList(query, result)
                }
            }
            .addOnFailureListener {
                geocodeFallbackList(query, result)
            }
    }

    private fun handleGetPlaceDetails(
        placeId: String,
        fallbackQuery: String,
        usePaidPlaces: Boolean,
        result: MethodChannel.Result,
    ) {
        val client = placesClient
        if (!usePaidPlaces || client == null || placeId.isEmpty()) {
            geocodeFallbackSingle(fallbackQuery, result)
            return
        }

        val request = FetchPlaceRequest.newInstance(
            placeId,
            listOf(Place.Field.LOCATION, Place.Field.FORMATTED_ADDRESS),
        )

        client.fetchPlace(request)
            .addOnSuccessListener { response ->
                val location = response.place.location
                if (location != null) {
                    result.success(
                        mapOf(
                            "lat" to location.latitude,
                            "lng" to location.longitude,
                            "formattedAddress" to response.place.formattedAddress,
                        ),
                    )
                } else {
                    geocodeFallbackSingle(fallbackQuery, result)
                }
            }
            .addOnFailureListener {
                geocodeFallbackSingle(fallbackQuery, result)
            }
    }

    private fun geocodeFallbackList(query: String, result: MethodChannel.Result) {
        if (!Geocoder.isPresent()) {
            result.success(emptyList<Map<String, Any?>>())
            return
        }
        placesExecutor.execute {
            val mapped = try {
                val geocoder = Geocoder(this, Locale("ar"))
                @Suppress("DEPRECATION")
                val addresses = geocoder.getFromLocationName("$query، اليمن", 5).orEmpty()
                addresses.map { addr ->
                    val title = addr.featureName?.takeIf { it.isNotBlank() }
                        ?: addr.thoroughfare?.takeIf { it.isNotBlank() }
                        ?: addr.locality?.takeIf { it.isNotBlank() }
                        ?: query
                    val parts = listOfNotNull(addr.subLocality, addr.locality, addr.adminArea, addr.countryName)
                        .filter { it.isNotBlank() }
                    val subtitle = if (parts.isNotEmpty()) parts.joinToString(" - ") else "اليمن"
                    mapOf(
                        "title" to title,
                        "subtitle" to subtitle,
                        "placeId" to null,
                        "lat" to addr.latitude,
                        "lng" to addr.longitude,
                    )
                }
            } catch (_: Exception) {
                emptyList()
            }
            mainHandler.post { result.success(mapped) }
        }
    }

    private fun geocodeFallbackSingle(query: String, result: MethodChannel.Result) {
        if (query.isBlank() || !Geocoder.isPresent()) {
            result.success(null)
            return
        }
        placesExecutor.execute {
            val mapped = try {
                val geocoder = Geocoder(this, Locale("ar"))
                @Suppress("DEPRECATION")
                val first = geocoder.getFromLocationName(query, 1)?.firstOrNull()
                if (first != null) {
                    mapOf(
                        "lat" to first.latitude,
                        "lng" to first.longitude,
                        "formattedAddress" to first.getAddressLine(0),
                    )
                } else {
                    null
                }
            } catch (_: Exception) {
                null
            }
            mainHandler.post { result.success(mapped) }
        }
    }
}
