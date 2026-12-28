package bot.askpenny.penny

import android.content.Intent
import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.compose.setContent
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.statusBarsPadding
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.AccountBalanceWallet
import androidx.compose.material.icons.rounded.CalendarMonth
import androidx.compose.material.icons.rounded.Home
import androidx.compose.material.icons.rounded.Mic
import androidx.compose.material.icons.rounded.ReceiptLong
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.ModalBottomSheet
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.core.content.FileProvider
import bot.askpenny.penny.crypto.FamilyVaultCrypto
import bot.askpenny.penny.model.HouseholdStore
import bot.askpenny.penny.model.PennyTab
import bot.askpenny.penny.ui.screens.AlertsSheetContent
import bot.askpenny.penny.ui.screens.AskPennyScreen
import bot.askpenny.penny.ui.screens.BillsScreen
import bot.askpenny.penny.ui.screens.BudgetScreen
import bot.askpenny.penny.ui.screens.BuildBudgetSheetContent
import bot.askpenny.penny.ui.screens.FamilyScreen
import bot.askpenny.penny.ui.screens.HomeScreen
import bot.askpenny.penny.ui.screens.PrivateVaultSheetContent
import bot.askpenny.penny.ui.screens.WelcomeScreen
import bot.askpenny.penny.ui.theme.PennyColors
import bot.askpenny.penny.ui.theme.PennyTheme
import kotlinx.coroutines.delay
import java.io.File

class MainActivity : ComponentActivity() {
    private val store = HouseholdStore()

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        setContent {
            PennyTheme {
                PennyAppRoot(store = store)
            }
        }
    }
}

@OptIn(ExperimentalMaterial3Api::class)
@Composable
private fun PennyAppRoot(store: HouseholdStore) {
    val context = LocalContext.current
    val state by store.state.collectAsState()

    var showBuildBudgetSheet by remember { mutableStateOf(false) }
    var showVaultSheet by remember { mutableStateOf(false) }
    var showAlertsSheet by remember { mutableStateOf(false) }
    var pendingRestoreUser by remember { mutableStateOf("") }
    var pendingRestorePass by remember { mutableStateOf("") }

    val restoreLauncher = rememberLauncherForActivityResult(
        contract = ActivityResultContracts.OpenDocument()
    ) { uri ->
        if (uri != null) {
            val content = context.contentResolver.openInputStream(uri)?.bufferedReader()?.use { it.readText() }
            if (content != null) {
                val ok = store.restoreVaultFromContent(content, pendingRestoreUser, pendingRestorePass)
                if (ok) showVaultSheet = false
            }
        }
    }

    fun shareTextFile(fileName: String, text: String, subject: String) {
        val dir = File(context.cacheDir, "vault_exports").apply { mkdirs() }
        val file = File(dir, fileName).apply { writeText(text) }
        val uri = FileProvider.getUriForFile(context, "${context.packageName}.fileprovider", file)
        val intent = Intent(Intent.ACTION_SEND).apply {
            type = "text/plain"
            putExtra(Intent.EXTRA_SUBJECT, subject)
            putExtra(Intent.EXTRA_STREAM, uri)
            addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
        }
        context.startActivity(Intent.createChooser(intent, subject))
    }

    fun sharePartnerWin() {
        val text = "Penny AI just found \$${state.yearlySavingsFound}/yr in savings for our family budget (Hulu + Xfinity) and keeps our electric, gas, and kids' sports schedules in one place. Check out Penny AI: https://askpenny.bot"
        val intent = Intent(Intent.ACTION_SEND).apply {
            type = "text/plain"
            putExtra(Intent.EXTRA_TEXT, text)
        }
        context.startActivity(Intent.createChooser(intent, "Share with Partner"))
    }

    LaunchedEffect(state.toastMessage) {
        if (state.toastMessage != null) {
            delay(2600)
            store.clearToast()
        }
    }

    Box(
        modifier = Modifier
            .fillMaxSize()
            .background(PennyColors.Canvas)
            .statusBarsPadding()
            .navigationBarsPadding()
    ) {
        if (!state.hasCompletedOnboarding) {
            WelcomeScreen(
                onEnterDemo = { store.completeOnboarding() },
                onConnectSimplifi = { store.completeOnboarding("Quicken Simplifi") },
                onOpenBuildBudget = { showBuildBudgetSheet = true },
                onOpenVault = { showVaultSheet = true }
            )
        } else {
            when (state.activeTab) {
                PennyTab.HOME -> HomeScreen(
                    state = state,
                    onOpenAlerts = { showAlertsSheet = true },
                    onOpenShare = { sharePartnerWin() },
                    onAskPenny = { store.selectTab(PennyTab.PENNY) },
                    onOpenBills = { store.selectTab(PennyTab.BILLS) }
                )
                PennyTab.BUDGET -> BudgetScreen(
                    state = state,
                    onOpenBuildBudget = { showBuildBudgetSheet = true },
                    onAskPennyRebalance = { store.applyAIBudgetChat("auto balance my budget") }
                )
                PennyTab.PENNY -> AskPennyScreen(
                    state = state,
                    onSendPrompt = { store.applyAIBudgetChat(it) }
                )
                PennyTab.BILLS -> BillsScreen(
                    state = state,
                    onCancelBill = { store.cancelBill(it) },
                    onNegotiateBill = { store.negotiateBill(it) },
                    onAddBill = { m, k, a, d -> store.addBill(m, k, a, d) },
                    onOpenShare = { sharePartnerWin() }
                )
                PennyTab.FAMILY -> FamilyScreen(
                    state = state,
                    onImportSampleIcs = { source ->
                        val sampleIcs = """
                            BEGIN:VCALENDAR
                            BEGIN:VEVENT
                            SUMMARY:$source Tournament Weekend
                            DTSTART:20261230T150000Z
                            LOCATION:Westside Sports Complex
                            END:VEVENT
                            END:VCALENDAR
                        """.trimIndent()
                        store.parseAndImportIcs(sampleIcs, source)
                    }
                )
            }

            // Floating 5-Tab Bar with Center Penny Orb
            Surface(
                modifier = Modifier
                    .align(Alignment.BottomCenter)
                    .padding(horizontal = 16.dp, vertical = 10.dp)
                    .fillMaxWidth(),
                shape = RoundedCornerShape(28.dp),
                color = PennyColors.Surface,
                shadowElevation = 10.dp
            ) {
                Row(
                    modifier = Modifier
                        .fillMaxWidth()
                        .padding(horizontal = 10.dp, vertical = 8.dp),
                    horizontalArrangement = Arrangement.SpaceAround,
                    verticalAlignment = Alignment.CenterVertically
                ) {
                    TabIconButton(Icons.Rounded.Home, "Home", state.activeTab == PennyTab.HOME) {
                        store.selectTab(PennyTab.HOME)
                    }
                    TabIconButton(Icons.Rounded.AccountBalanceWallet, "Budget", state.activeTab == PennyTab.BUDGET) {
                        store.selectTab(PennyTab.BUDGET)
                    }
                    Surface(
                        onClick = { store.selectTab(PennyTab.PENNY) },
                        modifier = Modifier.size(52.dp).clip(CircleShape),
                        color = PennyColors.Spruce
                    ) {
                        Box(contentAlignment = Alignment.Center) {
                            Icon(Icons.Rounded.Mic, contentDescription = "Ask Penny", tint = Color.White)
                        }
                    }
                    TabIconButton(Icons.Rounded.ReceiptLong, "Bills", state.activeTab == PennyTab.BILLS) {
                        store.selectTab(PennyTab.BILLS)
                    }
                    TabIconButton(Icons.Rounded.CalendarMonth, "Family", state.activeTab == PennyTab.FAMILY) {
                        store.selectTab(PennyTab.FAMILY)
                    }
                }
            }
        }

        if (state.toastMessage != null) {
            Surface(
                modifier = Modifier
                    .align(Alignment.TopCenter)
                    .padding(top = 12.dp),
                shape = RoundedCornerShape(24.dp),
                color = PennyColors.Ink
            ) {
                Text(
                    text = state.toastMessage!!,
                    color = Color.White,
                    fontSize = 13.sp,
                    fontWeight = FontWeight.SemiBold,
                    modifier = Modifier.padding(horizontal = 16.dp, vertical = 9.dp)
                )
            }
        }
    }

    if (showBuildBudgetSheet) {
        ModalBottomSheet(onDismissRequest = { showBuildBudgetSheet = false }) {
            BuildBudgetSheetContent(
                state = state,
                onAskAdjust = { store.applyAIBudgetChat(it) },
                onApprovePlan = {
                    store.approveAIBudgetPlan()
                    showBuildBudgetSheet = false
                },
                onDismiss = { showBuildBudgetSheet = false }
            )
        }
    }

    if (showVaultSheet) {
        ModalBottomSheet(onDismissRequest = { showVaultSheet = false }) {
            PrivateVaultSheetContent(
                state = state,
                onConnectMonarch = {
                    store.completeOnboarding("Monarch Money")
                    showVaultSheet = false
                },
                onCreateVault = { u, p -> store.createOrUnlockVault(u, p) },
                onShareRecoveryKey = {
                    val user = state.vaultUsername ?: "family"
                    val key = state.vaultRecoveryKey ?: return@PrivateVaultSheetContent
                    shareTextFile(
                        "PennyAI-Recovery-Key.txt",
                        FamilyVaultCrypto.buildRecoveryKitText(user, key),
                        "Save Penny AI Recovery Key"
                    )
                },
                onShareVaultBackup = {
                    val enc = state.vaultEncryptedJson ?: return@PrivateVaultSheetContent
                    shareTextFile("family-backup.pennyvault", enc, "Save Encrypted .pennyvault Backup")
                },
                onRestoreVaultClick = { u, p ->
                    pendingRestoreUser = u
                    pendingRestorePass = p
                    restoreLauncher.launch(arrayOf("*/*"))
                },
                onContinue = {
                    store.completeOnboarding()
                    showVaultSheet = false
                }
            )
        }
    }

    if (showAlertsSheet) {
        ModalBottomSheet(onDismissRequest = { showAlertsSheet = false }) {
            AlertsSheetContent(
                alerts = state.alerts,
                onAction = { store.handleAlertAction(it) },
                onClearAll = { store.clearAllAlerts() },
                onDismiss = { showAlertsSheet = false }
            )
        }
    }
}

@Composable
private fun TabIconButton(
    icon: androidx.compose.ui.graphics.vector.ImageVector,
    label: String,
    selected: Boolean,
    onClick: () -> Unit
) {
    IconButton(onClick = onClick) {
        Icon(
            imageVector = icon,
            contentDescription = label,
            tint = if (selected) PennyColors.Spruce else PennyColors.InkMuted
        )
    }
}
