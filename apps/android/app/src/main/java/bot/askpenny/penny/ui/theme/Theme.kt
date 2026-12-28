package bot.askpenny.penny.ui.theme

import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.lightColorScheme
import androidx.compose.runtime.Composable
import androidx.compose.ui.graphics.Color

object PennyColors {
    val Canvas = Color(0xFFF6F8F5)
    val Surface = Color(0xFFFFFFFF)
    val SurfaceSubtle = Color(0xFFF0F4F1)
    val Spruce = Color(0xFF1F6B52)
    val SpruceDeep = Color(0xFF144B39)
    val SpruceTint = Color(0xFFE7F3EE)
    val SpruceBorder = Color(0xFFC3DFD3)
    val Ink = Color(0xFF11211B)
    val InkSecondary = Color(0xFF53665E)
    val InkMuted = Color(0xFF81938B)
    val Hairline = Color(0xFFDFE7E2)
    val Coral = Color(0xFFC94A38)
    val CoralTint = Color(0xFFFCEEEB)
    val Amber = Color(0xFFB57315)
    val AmberTint = Color(0xFFFCF4E6)
}

private val PennyLightScheme = lightColorScheme(
    primary = PennyColors.Spruce,
    onPrimary = Color.White,
    primaryContainer = PennyColors.SpruceTint,
    onPrimaryContainer = PennyColors.SpruceDeep,
    secondary = PennyColors.SpruceDeep,
    background = PennyColors.Canvas,
    onBackground = PennyColors.Ink,
    surface = PennyColors.Surface,
    onSurface = PennyColors.Ink,
    surfaceVariant = PennyColors.SurfaceSubtle,
    onSurfaceVariant = PennyColors.InkSecondary,
    outline = PennyColors.Hairline,
    error = PennyColors.Coral
)

@Composable
fun PennyTheme(content: @Composable () -> Unit) {
    MaterialTheme(
        colorScheme = PennyLightScheme,
        content = content
    )
}
