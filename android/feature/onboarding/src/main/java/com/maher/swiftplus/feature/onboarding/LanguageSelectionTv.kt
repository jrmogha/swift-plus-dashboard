package com.maher.swiftplus.feature.onboarding

import androidx.compose.foundation.layout.*
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import com.maher.swiftplus.core.designsystem.components.SwiftPlusBrandMark
import com.maher.swiftplus.core.designsystem.components.SwiftPlusGlassPanel
import com.maher.swiftplus.core.designsystem.components.SwiftPlusLanguageOption
import com.maher.swiftplus.core.designsystem.components.SwiftPlusScreenBackground
import com.maher.swiftplus.core.designsystem.theme.SwiftPlusTextPrimary
import com.maher.swiftplus.core.designsystem.theme.SwiftPlusTextSecondary
import com.maher.swiftplus.core.designsystem.theme.SwiftPlusTypography
import com.maher.swiftplus.core.designsystem.theme.SwiftPlusThemeExt

@Composable
fun LanguageSelectionTv(onLanguageConfirmed: (String) -> Unit) {
    SwiftPlusScreenBackground {
        Box(
            modifier = Modifier
                .fillMaxSize()
                .padding(SwiftPlusThemeExt.spacing.extraLarge),
            contentAlignment = Alignment.Center
        ) {
            SwiftPlusGlassPanel(
                modifier = Modifier.width(680.dp)
            ) {
                Column(
                    modifier = Modifier.padding(SwiftPlusThemeExt.spacing.extraLarge),
                    horizontalAlignment = Alignment.CenterHorizontally
                ) {
                    SwiftPlusBrandMark(size = 72.dp)
                    Spacer(modifier = Modifier.height(SwiftPlusThemeExt.spacing.large))
                    
                    Text(
                        text = "Select Language / اختر اللغة",
                        style = SwiftPlusTypography.displayMedium,
                        color = SwiftPlusTextPrimary,
                        textAlign = TextAlign.Center
                    )
                    Spacer(modifier = Modifier.height(SwiftPlusThemeExt.spacing.medium))
                    
                    Row(
                        modifier = Modifier.fillMaxWidth().padding(top = SwiftPlusThemeExt.spacing.large),
                        horizontalArrangement = Arrangement.spacedBy(SwiftPlusThemeExt.spacing.large)
                    ) {
                        SwiftPlusLanguageOption(
                            modifier = Modifier.weight(1f),
                            title = "العربية",
                            subtitle = "Arabic",
                            onClick = { onLanguageConfirmed("ar") }
                        )
                        
                        SwiftPlusLanguageOption(
                            modifier = Modifier.weight(1f),
                            title = "English",
                            subtitle = "English",
                            onClick = { onLanguageConfirmed("en") }
                        )
                    }
                }
            }
        }
    }
}
