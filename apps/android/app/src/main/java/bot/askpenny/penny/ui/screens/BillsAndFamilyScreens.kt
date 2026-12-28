package bot.askpenny.penny.ui.screens

import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.LazyRow
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Button
import androidx.compose.material3.ButtonDefaults
import androidx.compose.material3.FilterChip
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import bot.askpenny.penny.model.BillKind
import bot.askpenny.penny.model.PennyUiState
import bot.askpenny.penny.model.RecurringBill
import bot.askpenny.penny.ui.theme.PennyColors
import java.util.Locale

@Composable
fun BillsScreen(
    state: PennyUiState,
    onCancelBill: (String) -> Unit,
    onNegotiateBill: (String) -> Unit,
    onAddBill: (String, BillKind, Double, String) -> Unit,
    onOpenShare: () -> Unit
) {
    var selectedFilter by remember { mutableStateOf<BillKind?>(null) }
    var showAddForm by remember { mutableStateOf(false) }
    var newMerchant by remember { mutableStateOf("") }
    var newAmount by remember { mutableStateOf("") }
    var newKind by remember { mutableStateOf(BillKind.UTILITY) }

    val filtered = remember(state.bills, selectedFilter) {
        if (selectedFilter == null) state.bills else state.bills.filter { it.kind == selectedFilter }
    }

    LazyColumn(
        modifier = Modifier
            .fillMaxSize()
            .background(PennyColors.Canvas),
        contentPadding = PaddingValues(start = 20.dp, end = 20.dp, top = 16.dp, bottom = 108.dp),
        verticalArrangement = Arrangement.spacedBy(12.dp)
    ) {
        item {
            Row(
                modifier = Modifier.fillMaxWidth(),
                horizontalArrangement = Arrangement.SpaceBetween,
                verticalAlignment = Alignment.CenterVertically
            ) {
                Column {
                    Text(
                        text = "Bills & Utilities",
                        fontSize = 24.sp,
                        fontWeight = FontWeight.Bold,
                        color = PennyColors.Ink
                    )
                    Text(
                        text = String.format(Locale.US, "\$%.2f/mo active · Electric, gas, water & plans", state.activeBillsTotal),
                        fontSize = 13.sp,
                        color = PennyColors.InkSecondary
                    )
                }
                Surface(
                    onClick = { showAddForm = !showAddForm },
                    shape = RoundedCornerShape(12.dp),
                    color = PennyColors.Spruce
                ) {
                    Text(
                        text = if (showAddForm) "Close" else "+ Add Bill",
                        color = Color.White,
                        fontSize = 12.5.sp,
                        fontWeight = FontWeight.Bold,
                        modifier = Modifier.padding(horizontal = 12.dp, vertical = 8.dp)
                    )
                }
            }
        }

        if (showAddForm) {
            item {
                Surface(
                    shape = RoundedCornerShape(18.dp),
                    color = PennyColors.Surface,
                    border = BorderStroke(1.dp, PennyColors.SpruceBorder)
                ) {
                    Column(
                        modifier = Modifier.padding(16.dp),
                        verticalArrangement = Arrangement.spacedBy(10.dp)
                    ) {
                        Text("Add Recurring Bill or Utility", fontWeight = FontWeight.Bold, color = PennyColors.Ink)
                        OutlinedTextField(
                            value = newMerchant,
                            onValueChange = { newMerchant = it },
                            label = { Text("Provider (e.g., Electric Co, Gas, Spotify)") },
                            modifier = Modifier.fillMaxWidth(),
                            singleLine = true
                        )
                        OutlinedTextField(
                            value = newAmount,
                            onValueChange = { newAmount = it },
                            label = { Text("Monthly amount (\$)") },
                            modifier = Modifier.fillMaxWidth(),
                            singleLine = true
                        )
                        LazyRow(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                            items(BillKind.entries) { kind ->
                                FilterChip(
                                    selected = newKind == kind,
                                    onClick = { newKind = kind },
                                    label = { Text(kind.label) }
                                )
                            }
                        }
                        Button(
                            onClick = {
                                val parsed = newAmount.toDoubleOrNull() ?: 0.0
                                if (newMerchant.isNotBlank() && parsed > 0.0) {
                                    onAddBill(newMerchant, newKind, parsed, "Due monthly")
                                    newMerchant = ""
                                    newAmount = ""
                                    showAddForm = false
                                }
                            },
                            modifier = Modifier.fillMaxWidth(),
                            colors = ButtonDefaults.buttonColors(containerColor = PennyColors.Spruce)
                        ) {
                            Text("Save Bill")
                        }
                    }
                }
            }
        }

        // Filter row (All / Utilities / Subscriptions / Internet / Kids Sports)
        item {
            LazyRow(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                item {
                    FilterChip(
                        selected = selectedFilter == null,
                        onClick = { selectedFilter = null },
                        label = { Text("All (${state.bills.size})") }
                    )
                }
                items(BillKind.entries) { kind ->
                    FilterChip(
                        selected = selectedFilter == kind,
                        onClick = { selectedFilter = if (selectedFilter == kind) null else kind },
                        label = { Text(kind.label) }
                    )
                }
            }
        }

        // Viral Victory Banner
        item {
            Surface(
                onClick = onOpenShare,
                shape = RoundedCornerShape(18.dp),
                color = PennyColors.SpruceTint,
                border = BorderStroke(1.dp, PennyColors.SpruceBorder)
            ) {
                Row(
                    modifier = Modifier.fillMaxWidth().padding(15.dp),
                    horizontalArrangement = Arrangement.SpaceBetween,
                    verticalAlignment = Alignment.CenterVertically
                ) {
                    Column(modifier = Modifier.weight(1f)) {
                        Text(
                            text = "\$${state.yearlySavingsFound}/yr Savings Opportunity",
                            fontWeight = FontWeight.Bold,
                            fontSize = 14.5.sp,
                            color = PennyColors.SpruceDeep
                        )
                        Text(
                            text = "Penny waits on hold and asks before confirming any change.",
                            fontSize = 12.sp,
                            color = PennyColors.InkSecondary
                        )
                    }
                    Spacer(modifier = Modifier.width(8.dp))
                    Text("Share", color = PennyColors.Spruce, fontWeight = FontWeight.Bold, fontSize = 13.sp)
                }
            }
        }

        items(filtered, key = { it.id }) { bill ->
            BillRowCard(
                bill = bill,
                onCancel = { onCancelBill(bill.id) },
                onNegotiate = { onNegotiateBill(bill.id) }
            )
        }
    }
}

@Composable
private fun BillRowCard(
    bill: RecurringBill,
    onCancel: () -> Unit,
    onNegotiate: () -> Unit
) {
    Surface(
        shape = RoundedCornerShape(18.dp),
        color = PennyColors.Surface,
        border = BorderStroke(1.dp, PennyColors.Hairline)
    ) {
        Column(modifier = Modifier.padding(16.dp)) {
            Row(
                modifier = Modifier.fillMaxWidth(),
                horizontalArrangement = Arrangement.SpaceBetween,
                verticalAlignment = Alignment.CenterVertically
            ) {
                Column(modifier = Modifier.weight(1f)) {
                    Text(
                        text = bill.merchant,
                        fontWeight = FontWeight.SemiBold,
                        fontSize = 15.5.sp,
                        color = PennyColors.Ink
                    )
                    Text(
                        text = "${bill.category} · ${bill.dueLabel}",
                        fontSize = 12.5.sp,
                        color = PennyColors.InkSecondary
                    )
                }
                Text(
                    text = if (bill.isCancelled) "\$0.00" else String.format(Locale.US, "\$%.2f", bill.amount - bill.negotiatedSavingsPerMonth),
                    fontWeight = FontWeight.Bold,
                    fontSize = 16.sp,
                    color = if (bill.isCancelled) PennyColors.InkMuted else PennyColors.Ink
                )
            }

            if (bill.actionHint != null) {
                Spacer(modifier = Modifier.height(8.dp))
                Row(
                    modifier = Modifier.fillMaxWidth(),
                    horizontalArrangement = Arrangement.SpaceBetween,
                    verticalAlignment = Alignment.CenterVertically
                ) {
                    Text(
                        text = bill.actionHint,
                        fontSize = 12.sp,
                        fontWeight = FontWeight.Medium,
                        color = if (bill.isCancelled || bill.negotiatedSavingsPerMonth > 0) PennyColors.Spruce else PennyColors.Amber,
                        modifier = Modifier.weight(1f)
                    )
                    if (!bill.isCancelled && bill.id == "hulu") {
                        Button(
                            onClick = onCancel,
                            shape = RoundedCornerShape(10.dp),
                            colors = ButtonDefaults.buttonColors(containerColor = PennyColors.Coral),
                            contentPadding = PaddingValues(horizontal = 12.dp, vertical = 4.dp)
                        ) {
                            Text("Cancel", fontSize = 12.sp)
                        }
                    } else if (bill.negotiatedSavingsPerMonth == 0.0 && bill.id == "xfinity") {
                        Button(
                            onClick = onNegotiate,
                            shape = RoundedCornerShape(10.dp),
                            colors = ButtonDefaults.buttonColors(containerColor = PennyColors.Spruce),
                            contentPadding = PaddingValues(horizontal = 12.dp, vertical = 4.dp)
                        ) {
                            Text("Negotiate", fontSize = 12.sp)
                        }
                    }
                }
            }
        }
    }
}

@Composable
fun FamilyScreen(
    state: PennyUiState,
    onImportSampleIcs: (String) -> Unit
) {
    LazyColumn(
        modifier = Modifier
            .fillMaxSize()
            .background(PennyColors.Canvas),
        contentPadding = PaddingValues(start = 20.dp, end = 20.dp, top = 16.dp, bottom = 108.dp),
        verticalArrangement = Arrangement.spacedBy(12.dp)
    ) {
        item {
            Text(
                text = "Family & Kids' Sports",
                fontSize = 24.sp,
                fontWeight = FontWeight.Bold,
                color = PennyColors.Ink
            )
            Text(
                text = "Subscribed PlayMetrics, GameChanger & TeamSnap feeds — zero inbox access required.",
                fontSize = 13.sp,
                color = PennyColors.InkSecondary
            )
        }

        item {
            Surface(
                shape = RoundedCornerShape(18.dp),
                color = PennyColors.SpruceTint,
                border = BorderStroke(1.dp, PennyColors.SpruceBorder)
            ) {
                Column(modifier = Modifier.padding(16.dp)) {
                    Text(
                        text = "Sync Subscribed Sports Calendar (.ics)",
                        fontWeight = FontWeight.Bold,
                        color = PennyColors.SpruceDeep,
                        fontSize = 14.5.sp
                    )
                    Spacer(modifier = Modifier.height(6.dp))
                    Text(
                        text = "Penny reads team schedules privately on your phone and links tournament fees to your budget.",
                        fontSize = 12.5.sp,
                        color = PennyColors.InkSecondary
                    )
                    Spacer(modifier = Modifier.height(10.dp))
                    Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                        Button(
                            onClick = { onImportSampleIcs("PlayMetrics") },
                            shape = RoundedCornerShape(10.dp),
                            colors = ButtonDefaults.buttonColors(containerColor = PennyColors.Spruce)
                        ) {
                            Text("Sync PlayMetrics", fontSize = 12.sp)
                        }
                        Surface(
                            onClick = { onImportSampleIcs("GameChanger") },
                            shape = RoundedCornerShape(10.dp),
                            color = PennyColors.Surface,
                            border = BorderStroke(1.dp, PennyColors.SpruceBorder)
                        ) {
                            Text(
                                text = "Sync GameChanger",
                                color = PennyColors.SpruceDeep,
                                fontSize = 12.sp,
                                fontWeight = FontWeight.SemiBold,
                                modifier = Modifier.padding(horizontal = 12.dp, vertical = 10.dp)
                            )
                        }
                    }
                }
            }
        }

        items(state.familyEvents, key = { it.id }) { ev ->
            Surface(
                shape = RoundedCornerShape(16.dp),
                color = PennyColors.Surface,
                border = BorderStroke(1.dp, PennyColors.Hairline)
            ) {
                Row(
                    modifier = Modifier.fillMaxWidth().padding(15.dp),
                    horizontalArrangement = Arrangement.SpaceBetween,
                    verticalAlignment = Alignment.CenterVertically
                ) {
                    Column(modifier = Modifier.weight(1f)) {
                        Text(ev.source.uppercase(), fontSize = 10.5.sp, fontWeight = FontWeight.Bold, color = PennyColors.Spruce)
                        Text(ev.title, fontSize = 15.sp, fontWeight = FontWeight.SemiBold, color = PennyColors.Ink)
                        Text(ev.location, fontSize = 12.5.sp, color = PennyColors.InkSecondary)
                    }
                    Text(ev.dateLabel, fontSize = 12.5.sp, fontWeight = FontWeight.SemiBold, color = PennyColors.Ink)
                }
            }
        }
    }
}
