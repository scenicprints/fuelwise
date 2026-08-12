package com.fuelwise.fuelwise

import android.content.ContentProvider
import android.content.ContentValues
import android.content.Context
import android.database.Cursor
import android.database.MatrixCursor
import android.net.Uri
import org.json.JSONArray
import org.json.JSONObject

/**
 * A read-only window onto the fuel log for Upkeep, which lives on the same
 * phone.
 *
 * Upkeep tracks maintenance and needs the odometer that already gets typed
 * in here on every fill-up. Routing that through a cloud repo meant creating
 * an access token and pasting it into two apps, which is absurd ceremony for
 * two apps six inches apart. This is the direct route: no token, no expiry,
 * no network, nothing to set up, and it works while FuelWise isn't running
 * because it reads the stored state rather than the live app.
 *
 * DELIBERATELY MINIMAL. It hands over vehicles and each fill-up's odometer
 * and date — nothing else. Trips, drives and their GPS traces never leave
 * this app. It is also strictly read-only: insert/update/delete do nothing,
 * so nothing outside FuelWise can alter the log.
 */
class UpkeepProvider : ContentProvider() {

    companion object {
        /** Must match what Upkeep queries. */
        const val AUTHORITY = "com.fuelwise.fuelwise.upkeep"

        /** shared_preferences stores Dart keys in this file, "flutter."-prefixed. */
        private const val PREFS = "FlutterSharedPreferences"
        private const val STATE_KEY = "flutter.fuelwise.state.v1"
        private const val COLUMN = "json"
    }

    override fun onCreate(): Boolean = true

    override fun query(
        uri: Uri,
        projection: Array<String>?,
        selection: String?,
        selectionArgs: Array<String>?,
        sortOrder: String?
    ): Cursor? {
        val ctx = context ?: return null
        return try {
            val raw = ctx
                .getSharedPreferences(PREFS, Context.MODE_PRIVATE)
                .getString(STATE_KEY, null) ?: return emptyCursor()
            MatrixCursor(arrayOf(COLUMN)).apply { addRow(arrayOf(minimal(raw))) }
        } catch (e: Exception) {
            // A crash here would surface inside Upkeep as an opaque failure.
            // An empty answer is honest and lets the caller say so plainly.
            emptyCursor()
        }
    }

    private fun emptyCursor(): Cursor = MatrixCursor(arrayOf(COLUMN))

    /**
     * Reduce the stored state to the only part Upkeep has any business with:
     * the cars, and each fill-up's mileage and date.
     */
    private fun minimal(raw: String): String {
        val src = JSONObject(raw)
        val out = JSONObject()

        out.put("vehicles", src.optJSONArray("vehicles") ?: JSONArray())

        val slimFills = JSONArray()
        val fills = src.optJSONArray("fillups") ?: JSONArray()
        for (i in 0 until fills.length()) {
            val f = fills.optJSONObject(i) ?: continue
            val odo = f.opt("odometer") ?: continue
            val date = f.opt("date") ?: continue
            val vehicleId = f.opt("vehicleId") ?: continue
            slimFills.put(
                JSONObject()
                    .put("vehicleId", vehicleId)
                    .put("date", date)
                    .put("odometer", odo)
            )
        }
        out.put("fillups", slimFills)
        return out.toString()
    }

    override fun getType(uri: Uri): String =
        "vnd.android.cursor.item/vnd.$AUTHORITY.log"

    // Read-only, permanently. Nothing outside FuelWise may change the log.
    override fun insert(uri: Uri, values: ContentValues?): Uri? = null

    override fun update(
        uri: Uri,
        values: ContentValues?,
        selection: String?,
        selectionArgs: Array<String>?
    ): Int = 0

    override fun delete(
        uri: Uri,
        selection: String?,
        selectionArgs: Array<String>?
    ): Int = 0
}
