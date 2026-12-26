@file:OptIn(androidx.compose.material3.ExperimentalMaterial3Api::class)

package dz.harafty.client

import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.compose.setContent
import androidx.compose.foundation.Image
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.Button
import androidx.compose.material3.Card
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.DropdownMenu
import androidx.compose.material3.DropdownMenuItem
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Scaffold
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.material3.TopAppBar
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.setValue
import androidx.compose.runtime.remember
import androidx.compose.runtime.mutableStateOf
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalLayoutDirection
import androidx.compose.ui.res.painterResource
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.text.input.PasswordVisualTransformation
import androidx.compose.ui.unit.LayoutDirection
import androidx.compose.ui.unit.dp
import androidx.lifecycle.viewmodel.compose.viewModel
import kotlinx.coroutines.delay

class MainActivity : ComponentActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        setContent { ClientApp() }
    }
}

@Composable
fun ClientApp(vm: ClientViewModel = viewModel()) {
    var showAdmin by remember { mutableStateOf(false) }
    var showArtisan by remember { mutableStateOf(false) }
    var showSplash by remember { mutableStateOf(true) }
    val state by vm.state.collectAsState()

    LaunchedEffect(Unit) {
        delay(1800)
        showSplash = false
    }

    if (showSplash) {
        SplashScreen()
        return
    }
    if (showAdmin) {
        CompositionLocalProvider(LocalLayoutDirection provides LayoutDirection.Rtl) {
            MaterialTheme {
                AdminModule(
                    onBack = { showAdmin = false },
                    onAdminSignOut = vm::signOut,
                    onSessionSync = vm::syncSession
                )
            }
        }
        return
    }
    if (state.isAuthenticated && state.needsProfile) {
        CompositionLocalProvider(LocalLayoutDirection provides LayoutDirection.Rtl) {
            MaterialTheme {
                ProfileSetupScreen(state, vm::updateDisplayName, vm::updatePhone, vm::completeProfile, vm::signOut)
            }
        }
        return
    }
    if (showArtisan) {
        LaunchedEffect(Unit) { vm.loadArtisanDashboard(); vm.loadNotifications(); vm.loadConversations() }
        CompositionLocalProvider(LocalLayoutDirection provides LayoutDirection.Rtl) {
            MaterialTheme {
                ArtisanDashboardScreen(
                    state = state,
                    onBack = { showArtisan = false },
                    onRefresh = { vm.loadArtisanDashboard(); vm.loadNotifications() },
                    onBecomeArtisan = vm::becomeArtisan,
                    onPublishService = vm::publishService,
                    onUpdateRequest = vm::updateArtisanRequestStatus,
                    onAddServiceArea = vm::addServiceArea,
                    onRemoveServiceArea = vm::removeServiceArea,
                    onMarkNotificationRead = vm::markNotificationRead,
                    onLoadConversations = vm::loadConversations,
                    onLoadMessages = vm::loadMessages,
                    onSendMessage = vm::sendMessage,
                    onMarkMessageRead = vm::markMessageRead
                )
            }
        }
        return
    }

    CompositionLocalProvider(LocalLayoutDirection provides LayoutDirection.Rtl) {
        MaterialTheme {
            if (!state.isAuthenticated && !state.isGuest) {
                AuthScreen(
                    state,
                    vm::updateEmail,
                    vm::updatePassword,
                    vm::updateDisplayName,
                    vm::updatePhone,
                    { if (state.isRegisterMode) vm.signUp() else vm.signIn() },
                    { vm.setRegisterMode(!state.isRegisterMode) },
                    vm::browseAsGuest
                )
            } else {
                ClientServicesScreen(
                    state = state,
                    onRefresh = { vm.loadServices(); vm.loadCustomerRequests(); vm.loadNotifications() },
                    onLogout = vm::signOut,
                    onName = vm::updateDisplayName,
                    onPhone = vm::updatePhone,
                    onSave = vm::saveProfile,
                    onAdmin = { showAdmin = true },
                    onArtisan = { showArtisan = true },
                    onRequestService = vm::createServiceRequest,
                    onLoadCommunes = vm::loadCommunes,
                    onMarkNotificationRead = vm::markNotificationRead,
                    onLoadConversations = vm::loadConversations,
                    onLoadMessages = vm::loadMessages,
                    onSendMessage = vm::sendMessage,
                    onMarkMessageRead = vm::markMessageRead
                )
            }
        }
    }
}

@Composable
private fun SplashScreen() {
    androidx.compose.foundation.layout.Box(
        modifier = Modifier.fillMaxSize(),
        contentAlignment = Alignment.Center
    ) {
        Column(horizontalAlignment = Alignment.CenterHorizontally) {
            Image(
                painter = painterResource(id = R.drawable.haraftydz_logo),
                contentDescription = "شعار HaraftyDz",
                modifier = Modifier.fillMaxWidth().padding(28.dp),
                contentScale = ContentScale.Fit
            )
            Text(
                "برمجة راهم محمد لمين",
                style = MaterialTheme.typography.titleMedium,
                color = MaterialTheme.colorScheme.primary
            )
        }
    }
}

@Composable
private fun AuthScreen(
    state: ClientUiState,
    onEmail: (String) -> Unit,
    onPassword: (String) -> Unit,
    onName: (String) -> Unit,
    onPhone: (String) -> Unit,
    onSubmit: () -> Unit,
    onToggle: () -> Unit,
    onGuest: () -> Unit
) {
    Scaffold(topBar = { TopAppBar(title = { Text("حرفتي DZ") }) }) { padding ->
        Column(
            Modifier.fillMaxSize().padding(padding).padding(24.dp),
            verticalArrangement = Arrangement.Center,
            horizontalAlignment = Alignment.CenterHorizontally
        ) {
            Text(if (state.isRegisterMode) "إنشاء حساب جديد" else "مرحبًا بك", style = MaterialTheme.typography.headlineMedium)
            if (state.isRegisterMode) {
                OutlinedTextField(state.displayName, onName, label = { Text("الاسم الكامل") }, singleLine = true, modifier = Modifier.fillMaxWidth().padding(top = 20.dp))
                OutlinedTextField(state.phone, onPhone, label = { Text("رقم الهاتف (اختياري)") }, singleLine = true, modifier = Modifier.fillMaxWidth().padding(top = 10.dp))
            }
            OutlinedTextField(state.email, onEmail, label = { Text("البريد الإلكتروني") }, singleLine = true, modifier = Modifier.fillMaxWidth().padding(top = 10.dp))
            OutlinedTextField(state.password, onPassword, label = { Text("كلمة المرور") }, visualTransformation = PasswordVisualTransformation(), singleLine = true, modifier = Modifier.fillMaxWidth().padding(top = 10.dp))
            state.error?.let { Text(it, color = MaterialTheme.colorScheme.error, modifier = Modifier.padding(top = 8.dp)) }
            state.notice?.let { Text(it, color = MaterialTheme.colorScheme.primary, modifier = Modifier.padding(top = 8.dp)) }
            Button(onClick = onSubmit, enabled = !state.isLoading, modifier = Modifier.fillMaxWidth().padding(top = 16.dp)) {
                if (state.isLoading) CircularProgressIndicator(strokeWidth = 2.dp) else Text(if (state.isRegisterMode) "إنشاء الحساب" else "تسجيل الدخول")
            }
            TextButton(onClick = onToggle) { Text(if (state.isRegisterMode) "لديك حساب؟ سجّل الدخول" else "ليس لديك حساب؟ أنشئ حسابًا") }
            OutlinedButton(onClick = onGuest, enabled = !state.isLoading, modifier = Modifier.fillMaxWidth()) { Text("التصفح بدون تسجيل") }
        }
    }
}

@Composable
private fun ProfileSetupScreen(
    state: ClientUiState,
    onName: (String) -> Unit,
    onPhone: (String) -> Unit,
    onSave: () -> Unit,
    onLogout: () -> Unit
) {
    Scaffold(topBar = { TopAppBar(title = { Text("إكمال الملف الشخصي") }, actions = { TextButton(onClick = onLogout) { Text("خروج") } }) }) { padding ->
        Column(Modifier.fillMaxSize().padding(padding).padding(24.dp), verticalArrangement = Arrangement.Center) {
            Text("أكمل بياناتك للبدء في استعمال حرفتي DZ")
            OutlinedTextField(state.displayName, onName, label = { Text("الاسم الكامل") }, singleLine = true, modifier = Modifier.fillMaxWidth().padding(top = 16.dp))
            OutlinedTextField(state.phone, onPhone, label = { Text("رقم الهاتف (اختياري)") }, singleLine = true, modifier = Modifier.fillMaxWidth().padding(top = 10.dp))
            state.error?.let { Text(it, color = MaterialTheme.colorScheme.error, modifier = Modifier.padding(top = 8.dp)) }
            Button(onClick = onSave, enabled = !state.isLoading, modifier = Modifier.fillMaxWidth().padding(top = 18.dp)) {
                if (state.isLoading) CircularProgressIndicator(strokeWidth = 2.dp) else Text("حفظ ومتابعة")
            }
        }
    }
}

@Composable
private fun ClientServicesScreen(
    state: ClientUiState,
    onRefresh: () -> Unit,
    onLogout: () -> Unit,
    onName: (String) -> Unit,
    onPhone: (String) -> Unit,
    onSave: () -> Unit,
    onAdmin: () -> Unit,
    onArtisan: () -> Unit,
    onRequestService: (String, String, String?) -> Unit,
    onLoadCommunes: () -> Unit,
    onMarkNotificationRead: (String) -> Unit,
    onLoadConversations: () -> Unit,
    onLoadMessages: (String) -> Unit,
    onSendMessage: (String, String) -> Unit,
    onMarkMessageRead: (String) -> Unit
) {
    var activeConversationId by remember { mutableStateOf<String?>(null) }
    var profileOpen by remember { mutableStateOf(false) }
    var selectedService by remember { mutableStateOf<ServiceRow?>(null) }
    var requestDescription by remember { mutableStateOf("") }
    var communeSearch by remember { mutableStateOf("") }
    var selectedCommuneId by remember { mutableStateOf("") }

    if (activeConversationId != null) {
        ChatScreen(
            state = state,
            conversationId = activeConversationId!!,
            onBack = { activeConversationId = null },
            onRefresh = { onLoadMessages(activeConversationId!!) },
            onSend = onSendMessage,
            onMarkRead = onMarkMessageRead
        )
        return
    }

    if (profileOpen) {
        ProfileScreen(state, onName, onPhone, onSave, { profileOpen = false }, onLogout)
        return
    }

    Scaffold(
        topBar = {
            TopAppBar(
                title = { Text("حرفتي DZ") },
                actions = {
                    if (state.isDesignatedSupervisor) {
                        TextButton(onClick = onAdmin) { Text("الإشراف") }
                    }
                    if (state.isGuest) {
                        TextButton(onClick = onLogout) { Text("دخول") }
                    } else {
                        TextButton(onClick = onArtisan) { Text("فضاء الحرفي") }
                        TextButton(onClick = { profileOpen = true }) { Text("ملفي") }
                        TextButton(onClick = onLogout) { Text("خروج") }
                    }
                }
            )
        }
    ) { padding ->
        LazyColumn(
            Modifier.fillMaxSize().padding(padding).padding(16.dp),
            verticalArrangement = Arrangement.spacedBy(12.dp)
        ) {
            item {
                if (state.isGuest) Text("أنت تتصفح كزائر — سجّل الدخول لطلب الخدمة", color = MaterialTheme.colorScheme.primary)
                Text("الخدمات المنشورة", style = MaterialTheme.typography.titleLarge)
                OutlinedButton(onClick = { onRefresh(); onLoadConversations() }, enabled = !state.isLoading, modifier = Modifier.padding(top = 8.dp)) { Text("تحديث الخدمات") }
            }
            state.error?.let { item { Text(it, color = MaterialTheme.colorScheme.error) } }
            state.notice?.let { item { Text(it, color = MaterialTheme.colorScheme.primary) } }
            if (!state.isGuest && state.conversations.isNotEmpty()) {
                item { Text("محادثاتي", style = MaterialTheme.typography.titleLarge, modifier = Modifier.padding(top = 8.dp)) }
                items(state.conversations, key = { it.id }) { conversation ->
                    Card(Modifier.fillMaxWidth()) {
                        Row(
                            Modifier.fillMaxWidth().padding(12.dp),
                            horizontalArrangement = Arrangement.SpaceBetween,
                            verticalAlignment = Alignment.CenterVertically
                        ) {
                            Text("محادثة الطلب ${conversation.request_id?.take(8) ?: "—"}")
                            TextButton(onClick = {
                                activeConversationId = conversation.id
                                onLoadMessages(conversation.id)
                            }) { Text("فتح") }
                        }
                    }
                }
            }
            if (!state.isGuest && state.notifications.isNotEmpty()) {
                item { Text("الإشعارات", style = MaterialTheme.typography.titleLarge, modifier = Modifier.padding(top = 8.dp)) }
                items(state.notifications, key = { it.id }) { notification ->
                    Card(Modifier.fillMaxWidth()) {
                        Column(Modifier.padding(14.dp)) {
                            Text(notification.title, style = MaterialTheme.typography.titleMedium)
                            Text(notification.body)
                            if (notification.read_at == null) {
                                TextButton(onClick = { onMarkNotificationRead(notification.id) }) {
                                    Text("تمييز كمقروء")
                                }
                            } else {
                                Text("مقروء", color = MaterialTheme.colorScheme.primary, style = MaterialTheme.typography.bodySmall)
                            }
                        }
                    }
                }
            }
            if (state.isLoading && state.services.isEmpty()) item { CircularProgressIndicator(modifier = Modifier.padding(24.dp)) }
            if (!state.isLoading && state.services.isEmpty()) item { Text("لا توجد خدمات منشورة حاليًا") }
            items(state.services, key = { it.id }) { service ->
                Card(Modifier.fillMaxWidth()) {
                    Column(Modifier.padding(16.dp)) {
                        Text(service.title, style = MaterialTheme.typography.titleMedium)
                        service.description?.let { Text(it) }
                        Text("الحرفي: ${service.artisan_id.take(8)}…")
                        Row(
                            Modifier.fillMaxWidth().padding(top = 8.dp),
                            horizontalArrangement = Arrangement.SpaceBetween,
                            verticalAlignment = Alignment.CenterVertically
                        ) {
                            Text(formatPrice(service.price_min, service.price_max))
                            Button(
                                onClick = {
                                    selectedService = service
                                    requestDescription = ""
                                    communeSearch = ""
                                    selectedCommuneId = ""
                                    onLoadCommunes()
                                },
                                enabled = !state.isGuest
                            ) {
                                Text(if (state.isGuest) "سجّل الدخول للطلب" else "طلب الخدمة")
                            }
                        }
                    }
                }
            }
            if (!state.isGuest) {
                item { Text("طلباتي", style = MaterialTheme.typography.titleLarge, modifier = Modifier.padding(top = 12.dp)) }
                if (state.customerRequests.isEmpty()) {
                    item { Text("لم ترسل أي طلب خدمة بعد") }
                }
                items(state.customerRequests, key = { it.id }) { request ->
                    Card(Modifier.fillMaxWidth()) {
                        Column(Modifier.padding(14.dp)) {
                            Text(request.description, style = MaterialTheme.typography.titleMedium)
                            Text("الحالة: ${requestStatusLabel(request.status)}")
                            Text("رقم الطلب: ${request.id.take(8)}…", style = MaterialTheme.typography.bodySmall)
                        }
                    }
                }
            }
        }
    }

    selectedService?.let { service ->
        AlertDialog(
            onDismissRequest = { selectedService = null },
            title = { Text("طلب الخدمة: ${service.title}") },
            text = {
                Column(verticalArrangement = Arrangement.spacedBy(10.dp)) {
                    OutlinedTextField(
                        value = requestDescription,
                        onValueChange = { requestDescription = it },
                        label = { Text("اشرح ما تحتاجه") },
                        minLines = 3,
                        modifier = Modifier.fillMaxWidth()
                    )
                    Box {
                        OutlinedTextField(
                            value = communeSearch,
                            onValueChange = {
                                communeSearch = it
                                selectedCommuneId = ""
                            },
                            label = { Text("ابحث عن بلديتك (اختياري)") },
                            singleLine = true,
                            modifier = Modifier.fillMaxWidth()
                        )
                        DropdownMenu(
                            expanded = communeSearch.isNotBlank() && selectedCommuneId.isBlank(),
                            onDismissRequest = { communeSearch = "" }
                        ) {
                            val matches = state.communes.filter {
                                it.name_ar.contains(communeSearch, ignoreCase = true) ||
                                    it.name_fr.contains(communeSearch, ignoreCase = true) ||
                                    it.code.contains(communeSearch)
                            }.take(15)
                            matches.forEach { commune ->
                                DropdownMenuItem(
                                    text = { Text("${commune.name_ar} — ${commune.code}") },
                                    onClick = {
                                        communeSearch = commune.name_ar
                                        selectedCommuneId = commune.id
                                    }
                                )
                            }
                            if (matches.isEmpty() && state.communes.isNotEmpty()) {
                                DropdownMenuItem(text = { Text("لا توجد نتائج") }, onClick = { communeSearch = "" })
                            }
                        }
                    }
                    if (selectedCommuneId.isNotBlank()) {
                        Text("البلدية المحددة: $communeSearch", color = MaterialTheme.colorScheme.primary)
                    }
                    if (state.communes.isEmpty()) {
                        Text("يمكنك إرسال الطلب دون تحديد البلدية", style = MaterialTheme.typography.bodySmall)
                    }
                }
            },
            confirmButton = {
                Button(
                    onClick = {
                        onRequestService(service.artisan_id, requestDescription, selectedCommuneId.ifBlank { null })
                        selectedService = null
                    },
                    enabled = requestDescription.isNotBlank()
                ) { Text("إرسال الطلب") }
            },
            dismissButton = { TextButton(onClick = { selectedService = null }) { Text("إلغاء") } }
        )
    }
}

@Composable
private fun ArtisanDashboardScreen(
    state: ClientUiState,
    onBack: () -> Unit,
    onRefresh: () -> Unit,
    onBecomeArtisan: (String, String?) -> Unit,
    onPublishService: (String, String, String, String) -> Unit,
    onUpdateRequest: (String, String) -> Unit,
    onAddServiceArea: (String) -> Unit,
    onRemoveServiceArea: (String) -> Unit,
    onMarkNotificationRead: (String) -> Unit,
    onLoadConversations: () -> Unit,
    onLoadMessages: (String) -> Unit,
    onSendMessage: (String, String) -> Unit,
    onMarkMessageRead: (String) -> Unit
) {
    var activeConversationId by remember { mutableStateOf<String?>(null) }
    var bio by remember { mutableStateOf("") }
    var selectedCategory by remember { mutableStateOf("") }
    var categoryMenuExpanded by remember { mutableStateOf(false) }
    var areaSearch by remember { mutableStateOf("") }
    var selectedAreaId by remember { mutableStateOf("") }
    var areaMenuExpanded by remember { mutableStateOf(false) }
    var serviceTitle by remember { mutableStateOf("") }
    var serviceDescription by remember { mutableStateOf("") }
    var minPrice by remember { mutableStateOf("") }
    var maxPrice by remember { mutableStateOf("") }

    if (activeConversationId != null) {
        ChatScreen(
            state = state,
            conversationId = activeConversationId!!,
            onBack = { activeConversationId = null },
            onRefresh = { onLoadMessages(activeConversationId!!) },
            onSend = onSendMessage,
            onMarkRead = onMarkMessageRead
        )
        return
    }

    Scaffold(
        topBar = {
            TopAppBar(
                title = { Text("فضاء الحرفي") },
                navigationIcon = { TextButton(onClick = onBack) { Text("رجوع") } },
                actions = { TextButton(onClick = { onRefresh(); onLoadConversations() }) { Text("تحديث") } }
            )
        }
    ) { padding ->
        Column(
            Modifier.fillMaxSize().padding(padding).padding(16.dp).verticalScroll(rememberScrollState()),
            verticalArrangement = Arrangement.spacedBy(12.dp)
        ) {
            state.error?.let { Text(it, color = MaterialTheme.colorScheme.error) }
            state.notice?.let { Text(it, color = MaterialTheme.colorScheme.primary) }
            if (state.conversations.isNotEmpty()) {
                Text("محادثاتي", style = MaterialTheme.typography.titleMedium)
                state.conversations.forEach { conversation ->
                    Row(
                        Modifier.fillMaxWidth(),
                        horizontalArrangement = Arrangement.SpaceBetween,
                        verticalAlignment = Alignment.CenterVertically
                    ) {
                        Text("محادثة الطلب ${conversation.request_id?.take(8) ?: "—"}")
                        TextButton(onClick = {
                            activeConversationId = conversation.id
                            onLoadMessages(conversation.id)
                        }) { Text("فتح") }
                    }
                }
            }
            if (state.notifications.isNotEmpty()) {
                Text("إشعاراتك", style = MaterialTheme.typography.titleMedium)
                state.notifications.forEach { notification ->
                    Card(Modifier.fillMaxWidth()) {
                        Column(Modifier.padding(12.dp)) {
                            Text(notification.title, style = MaterialTheme.typography.titleSmall)
                            Text(notification.body)
                            if (notification.read_at == null) {
                                TextButton(onClick = { onMarkNotificationRead(notification.id) }) {
                                    Text("تمييز كمقروء")
                                }
                            }
                        }
                    }
                }
            }
            if (state.artisanProfile == null) {
                Text("أنشئ ملفك الحرفي لعرض خدماتك واستقبال طلبات الزبائن", style = MaterialTheme.typography.titleMedium)
                Box {
                    OutlinedButton(onClick = { categoryMenuExpanded = true }) {
                        Text(state.categories.firstOrNull { it.id == selectedCategory }?.name_ar ?: "اختر التخصص (اختياري)")
                    }
                    DropdownMenu(
                        expanded = categoryMenuExpanded,
                        onDismissRequest = { categoryMenuExpanded = false }
                    ) {
                        state.categories.forEach { category ->
                            DropdownMenuItem(
                                text = { Text(category.name_ar) },
                                onClick = {
                                    selectedCategory = category.id
                                    categoryMenuExpanded = false
                                }
                            )
                        }
                    }
                }
                OutlinedTextField(
                    value = bio,
                    onValueChange = { bio = it },
                    label = { Text("نبذة عن خبرتك ومجال عملك (اختياري)") },
                    minLines = 3,
                    modifier = Modifier.fillMaxWidth()
                )
                Button(onClick = { onBecomeArtisan(bio, selectedCategory.ifBlank { null }) }, enabled = !state.isLoading) {
                    if (state.isLoading) CircularProgressIndicator(strokeWidth = 2.dp) else Text("إنشاء ملف حرفي")
                }
            } else {
                Text("ملفك الحرفي نشط", style = MaterialTheme.typography.titleLarge, color = MaterialTheme.colorScheme.primary)
                state.artisanProfile.bio?.let { Text(it) }

                Text("مناطق العمل", style = MaterialTheme.typography.titleMedium)
                Box {
                    OutlinedTextField(
                        value = areaSearch,
                        onValueChange = {
                            areaSearch = it
                            selectedAreaId = ""
                            areaMenuExpanded = true
                        },
                        label = { Text("ابحث عن بلدية تغطيها") },
                        singleLine = true,
                        modifier = Modifier.fillMaxWidth()
                    )
                    DropdownMenu(
                        expanded = areaMenuExpanded && areaSearch.isNotBlank() && selectedAreaId.isBlank(),
                        onDismissRequest = { areaMenuExpanded = false }
                    ) {
                        state.communes.filter {
                            it.name_ar.contains(areaSearch, ignoreCase = true) ||
                                it.name_fr.contains(areaSearch, ignoreCase = true) ||
                                it.code.contains(areaSearch)
                        }.take(15).forEach { commune ->
                            DropdownMenuItem(
                                text = { Text("${commune.name_ar} — ${commune.code}") },
                                onClick = {
                                    areaSearch = commune.name_ar
                                    selectedAreaId = commune.id
                                    areaMenuExpanded = false
                                }
                            )
                        }
                    }
                }
                Button(
                    onClick = {
                        onAddServiceArea(selectedAreaId)
                        areaSearch = ""
                        selectedAreaId = ""
                    },
                    enabled = selectedAreaId.isNotBlank() && !state.isLoading
                ) { Text("إضافة البلدية إلى مناطق عملي") }
                if (state.serviceAreas.isEmpty()) {
                    Text("لم تحدد مناطق عمل بعد")
                } else {
                    state.serviceAreas.forEach { area ->
                        val communeName = state.communes.firstOrNull { it.id == area.commune_id }?.name_ar ?: "بلدية"
                        Row(
                            Modifier.fillMaxWidth(),
                            horizontalArrangement = Arrangement.SpaceBetween,
                            verticalAlignment = Alignment.CenterVertically
                        ) {
                            Text(communeName)
                            TextButton(onClick = { onRemoveServiceArea(area.commune_id) }) { Text("إزالة") }
                        }
                    }
                }

                Text("إضافة خدمة جديدة", style = MaterialTheme.typography.titleMedium)
                OutlinedTextField(serviceTitle, { serviceTitle = it }, label = { Text("اسم الخدمة") }, modifier = Modifier.fillMaxWidth(), singleLine = true)
                OutlinedTextField(serviceDescription, { serviceDescription = it }, label = { Text("وصف الخدمة") }, modifier = Modifier.fillMaxWidth(), minLines = 2)
                Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                    OutlinedTextField(minPrice, { minPrice = it }, label = { Text("السعر الأدنى دج") }, modifier = Modifier.weight(1f), singleLine = true)
                    OutlinedTextField(maxPrice, { maxPrice = it }, label = { Text("السعر الأعلى دج") }, modifier = Modifier.weight(1f), singleLine = true)
                }
                Button(
                    onClick = { onPublishService(serviceTitle, serviceDescription, minPrice, maxPrice); serviceTitle = ""; serviceDescription = ""; minPrice = ""; maxPrice = "" },
                    enabled = !state.isLoading && serviceTitle.isNotBlank()
                ) { Text("نشر الخدمة") }

                Text("خدماتي المنشورة", style = MaterialTheme.typography.titleMedium)
                if (state.artisanServices.isEmpty()) Text("لم تنشر أي خدمة بعد")
                state.artisanServices.forEach { service ->
                    Card(Modifier.fillMaxWidth()) {
                        Column(Modifier.padding(12.dp)) {
                            Text(service.title, style = MaterialTheme.typography.titleSmall)
                            service.description?.let { Text(it) }
                            Text(formatPrice(service.price_min, service.price_max))
                            Text(if (service.is_active) "منشورة" else "موقوفة", color = MaterialTheme.colorScheme.primary)
                        }
                    }
                }

                Text("طلبات الزبائن", style = MaterialTheme.typography.titleMedium)
                if (state.artisanRequests.isEmpty()) Text("لا توجد طلبات واردة حاليًا")
                state.artisanRequests.forEach { request ->
                    Card(Modifier.fillMaxWidth()) {
                        Column(Modifier.padding(12.dp)) {
                            Text(request.description)
                            Text("الحالة: ${requestStatusLabel(request.status)}")
                            if (request.status == "pending") {
                                Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                                    Button(onClick = { onUpdateRequest(request.id, "accepted") }) { Text("قبول") }
                                    OutlinedButton(onClick = { onUpdateRequest(request.id, "rejected") }) { Text("رفض") }
                                }
                            } else if (request.status == "accepted") {
                                Button(onClick = { onUpdateRequest(request.id, "completed") }) { Text("تحديد كمكتمل") }
                            }
                        }
                    }
                }
            }
        }
    }
}

@Composable
private fun ChatScreen(
    state: ClientUiState,
    conversationId: String,
    onBack: () -> Unit,
    onRefresh: () -> Unit,
    onSend: (String, String) -> Unit,
    onMarkRead: (String) -> Unit
) {
    var draft by remember(conversationId) { mutableStateOf("") }
    val messages = state.messages.filter { it.conversation_id == conversationId }

    LaunchedEffect(conversationId, state.messages) {
        messages
            .filter { it.sender_id != state.currentUserId && it.read_at == null }
            .forEach { onMarkRead(it.id) }
    }

    Scaffold(
        topBar = {
            TopAppBar(
                title = { Text("المحادثة") },
                navigationIcon = { TextButton(onClick = onBack) { Text("رجوع") } },
                actions = { TextButton(onClick = onRefresh) { Text("تحديث") } }
            )
        }
    ) { padding ->
        Column(Modifier.fillMaxSize().padding(padding)) {
            state.error?.let { Text(it, color = MaterialTheme.colorScheme.error, modifier = Modifier.padding(horizontal = 12.dp, vertical = 4.dp)) }
            state.notice?.let { Text(it, color = MaterialTheme.colorScheme.primary, modifier = Modifier.padding(horizontal = 12.dp, vertical = 4.dp)) }
            LazyColumn(
                modifier = Modifier.weight(1f).fillMaxWidth().padding(horizontal = 12.dp, vertical = 8.dp),
                verticalArrangement = Arrangement.spacedBy(8.dp)
            ) {
                if (messages.isEmpty()) {
                    item { Text("لا توجد رسائل بعد. ابدأ المحادثة.") }
                }
                items(messages, key = { it.id }) { message ->
                    val mine = message.sender_id == state.currentUserId
                    Row(
                        Modifier.fillMaxWidth(),
                        horizontalArrangement = if (mine) Arrangement.End else Arrangement.Start
                    ) {
                        Card(Modifier.fillMaxWidth(0.88f)) {
                            Column(Modifier.padding(12.dp)) {
                                Text(if (mine) "أنا" else "الطرف الآخر", style = MaterialTheme.typography.labelSmall, color = MaterialTheme.colorScheme.primary)
                                Text(message.body)
                                if (mine && message.read_at != null) {
                                    Text("تمت القراءة", style = MaterialTheme.typography.bodySmall)
                                }
                            }
                        }
                    }
                }
            }
            Row(
                Modifier.fillMaxWidth().padding(10.dp),
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.spacedBy(8.dp)
            ) {
                OutlinedTextField(
                    value = draft,
                    onValueChange = { draft = it },
                    label = { Text("اكتب رسالتك") },
                    modifier = Modifier.weight(1f),
                    maxLines = 3
                )
                Button(
                    onClick = {
                        onSend(conversationId, draft)
                        draft = ""
                    },
                    enabled = draft.isNotBlank()
                ) { Text("إرسال") }
            }
        }
    }
}

@Composable
private fun ProfileScreen(
    state: ClientUiState,
    onName: (String) -> Unit,
    onPhone: (String) -> Unit,
    onSave: () -> Unit,
    onBack: () -> Unit,
    onLogout: () -> Unit
) {
    Scaffold(
        topBar = {
            TopAppBar(
                title = { Text("ملفي الشخصي") },
                navigationIcon = { TextButton(onClick = onBack) { Text("رجوع") } },
                actions = { TextButton(onClick = onLogout) { Text("خروج") } }
            )
        }
    ) { padding ->
        Column(Modifier.fillMaxSize().padding(padding).padding(24.dp)) {
            Text("بيانات الحساب", style = MaterialTheme.typography.headlineSmall)
            OutlinedTextField(state.displayName, onName, label = { Text("الاسم الكامل") }, modifier = Modifier.fillMaxWidth().padding(top = 20.dp), singleLine = true)
            OutlinedTextField(state.phone, onPhone, label = { Text("رقم الهاتف") }, modifier = Modifier.fillMaxWidth().padding(top = 12.dp), singleLine = true)
            state.error?.let { Text(it, color = MaterialTheme.colorScheme.error, modifier = Modifier.padding(top = 12.dp)) }
            state.notice?.let { Text(it, color = MaterialTheme.colorScheme.primary, modifier = Modifier.padding(top = 12.dp)) }
            Button(onClick = onSave, enabled = !state.isLoading, modifier = Modifier.fillMaxWidth().padding(top = 20.dp)) { Text("حفظ التغييرات") }
        }
    }
}

internal fun requestStatusLabel(status: String): String = when (status) {
    "pending" -> "قيد الانتظار"
    "accepted" -> "مقبول"
    "in_progress" -> "قيد التنفيذ"
    "completed" -> "مكتمل"
    "rejected" -> "مرفوض"
    "cancelled" -> "ملغي"
    else -> status
}

internal fun formatPrice(min: Double?, max: Double?): String = when {
    min != null && max != null -> "${min.toInt()} – ${max.toInt()} دج"
    min != null -> "ابتداءً من ${min.toInt()} دج"
    else -> "السعر عند الطلب"
}
