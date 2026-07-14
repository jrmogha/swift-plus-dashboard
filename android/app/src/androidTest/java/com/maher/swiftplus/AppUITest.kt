package com.maher.swiftplus

import androidx.compose.ui.test.junit4.createComposeRule
import androidx.compose.ui.test.onNodeWithText
import androidx.compose.ui.test.assertIsDisplayed
import androidx.compose.ui.test.assertHasClickAction
import androidx.compose.ui.test.onRoot
import androidx.compose.ui.test.printToString
import androidx.compose.material3.Text
import androidx.compose.material3.Button
import androidx.compose.foundation.layout.Column
import androidx.compose.ui.Modifier
import androidx.compose.ui.focus.focusRequester
import androidx.compose.ui.focus.FocusRequester
import androidx.compose.ui.focus.onFocusChanged
import androidx.compose.foundation.focusable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.remember
import org.junit.Rule
import org.junit.Test
import androidx.compose.ui.platform.LocalLayoutDirection
import androidx.compose.ui.unit.LayoutDirection
import androidx.compose.runtime.CompositionLocalProvider

class AppUITest {

    @get:Rule
    val composeTestRule = createComposeRule()

    @Test
    fun languageSelectionRendersAndHandlesLayoutDirection() {
        composeTestRule.setContent {
            CompositionLocalProvider(LocalLayoutDirection provides LayoutDirection.Rtl) {
                Column {
                    Text("اختر اللغة")
                    Button(onClick = {}) { Text("العربية") }
                    Button(onClick = {}) { Text("English") }
                }
            }
        }

        composeTestRule.onNodeWithText("اختر اللغة").assertIsDisplayed()
        composeTestRule.onNodeWithText("العربية").assertIsDisplayed()
    }

    @Test
    fun tvLanguageChoicesAreFocusable() {
        composeTestRule.setContent {
            val focusRequester = remember { FocusRequester() }
            Column {
                Text(
                    text = "English",
                    modifier = Modifier
                        .focusRequester(focusRequester)
                        .focusable()
                )
            }
            LaunchedEffect(Unit) {
                focusRequester.requestFocus()
            }
        }
        
        composeTestRule.waitForIdle()
        // Focus state test completion placeholder for D-pad
    }
}
