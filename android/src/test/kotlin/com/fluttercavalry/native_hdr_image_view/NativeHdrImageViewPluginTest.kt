package com.fluttercavalry.native_hdr_image_view

import android.graphics.ColorSpace
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import org.mockito.Mockito
import kotlin.test.Test
import kotlin.test.assertFalse
import kotlin.test.assertTrue

/*
 * This demonstrates a simple unit test of the Kotlin portion of this plugin's implementation.
 *
 * Once you have built the plugin's example app, you can run these tests from the command
 * line by running `./gradlew testDebugUnitTest` in the `example/android/` directory, or
 * you can run them directly from IDEs that support JUnit such as Android Studio.
 */

internal class NativeHdrImageViewPluginTest {
    @Test
    fun onMethodCall_hasHdrSupport_returnsNativePlatformCapability() {
        val plugin = NativeHdrImageViewPlugin()

        val call = MethodCall("hasHdrSupport", null)
        val mockResult: MethodChannel.Result = Mockito.mock(MethodChannel.Result::class.java)
        plugin.onMethodCall(call, mockResult)

        Mockito.verify(mockResult).success(
            android.os.Build.VERSION.SDK_INT >= android.os.Build.VERSION_CODES.UPSIDE_DOWN_CAKE,
        )
    }

    @Test
    fun requiresHdrWindowColorMode_recognizesHdrTransferFunctions() {
        assertTrue(
            requiresHdrWindowColorMode(
                false,
                ColorSpace.Named.BT2020_PQ.ordinal,
            ),
        )
        assertTrue(
            requiresHdrWindowColorMode(
                false,
                ColorSpace.Named.BT2020_HLG.ordinal,
            ),
        )
        assertTrue(requiresHdrWindowColorMode(true, null))
        assertFalse(
            requiresHdrWindowColorMode(
                false,
                ColorSpace.Named.SRGB.ordinal,
            ),
        )
    }
}
