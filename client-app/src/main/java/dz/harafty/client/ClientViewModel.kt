package dz.harafty.client

import androidx.lifecycle.ViewModel
import androidx.lifecycle.viewModelScope
import io.github.jan.supabase.auth.providers.builtin.Email
import io.github.jan.supabase.auth.auth
import io.github.jan.supabase.postgrest.from
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.launch
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.JsonObject

@Serializable
data class ServiceRow(
    val id: String,
    val artisan_id: String,
    val title: String,
    val description: String? = null,
    val price_min: Double? = null,
    val price_max: Double? = null,
    val is_active: Boolean = true
)

@Serializable
data class ProfileRow(
    val id: String,
    val display_name: String,
    val phone: String? = null,
    val locale: String = "ar",
    val is_active: Boolean = true
)

@Serializable
data class NewProfileRow(
    val id: String,
    val display_name: String,
    val phone: String? = null
)

@Serializable
data class CategoryRow(
    val id: String,
    val name_ar: String,
    val name_fr: String,
    val is_active: Boolean = true
)

@Serializable
data class CommuneRow(
    val id: String,
    val code: String,
    val wilaya_id: String,
    val name_ar: String,
    val name_fr: String,
    val is_active: Boolean = true
)

@Serializable
data class ConversationRow(
    val id: String,
    val request_id: String? = null,
    val created_at: String? = null
)

@Serializable
data class MessageRow(
    val id: String,
    val conversation_id: String,
    val sender_id: String,
    val body: String,
    val attachment_path: String? = null,
    val created_at: String? = null,
    val read_at: String? = null
)

@Serializable
data class NewMessageRow(
    val conversation_id: String,
    val sender_id: String,
    val body: String
)

@Serializable
data class NotificationRow(
    val id: String,
    val user_id: String,
    val title: String,
    val body: String,
    val kind: String,
    val data: JsonObject = JsonObject(emptyMap()),
    val read_at: String? = null,
    val created_at: String? = null
)

@Serializable
data class ServiceAreaRow(
    val artisan_id: String,
    val commune_id: String
)

@Serializable
data class NewServiceAreaRow(
    val artisan_id: String,
    val commune_id: String
)

@Serializable
data class NewServiceRequestRow(
    val customer_id: String,
    val artisan_id: String,
    val description: String,
    val commune_id: String? = null
)

@Serializable
data class ArtisanProfileRow(
    val user_id: String,
    val category_id: String? = null,
    val bio: String? = null,
    val is_available: Boolean = true
)

@Serializable
data class NewArtisanProfileRow(
    val user_id: String,
    val category_id: String? = null,
    val bio: String? = null
)

@Serializable
data class NewServiceRow(
    val artisan_id: String,
    val title: String,
    val description: String? = null,
    val price_min: Double? = null,
    val price_max: Double? = null
)

@Serializable
data class ArtisanRequestRow(
    val id: String,
    val customer_id: String,
    val artisan_id: String? = null,
    val description: String,
    val status: String = "pending",
    val created_at: String? = null
)

private data class ArtisanDashboardData(
    val profile: ArtisanProfileRow?,
    val categories: List<CategoryRow>,
    val services: List<ServiceRow>,
    val requests: List<ArtisanRequestRow>,
    val serviceAreas: List<ServiceAreaRow>,
    val communes: List<CommuneRow>
)

data class ClientUiState(
    val email: String = "",
    val password: String = "",
    val displayName: String = "",
    val phone: String = "",
    val isRegisterMode: Boolean = false,
    val isAuthenticated: Boolean = false,
    val currentUserId: String? = null,
    val isGuest: Boolean = false,
    val isDesignatedSupervisor: Boolean = false,
    val isLoading: Boolean = false,
    val needsProfile: Boolean = false,
    val services: List<ServiceRow> = emptyList(),
    val customerRequests: List<ArtisanRequestRow> = emptyList(),
    val notifications: List<NotificationRow> = emptyList(),
    val conversations: List<ConversationRow> = emptyList(),
    val messages: List<MessageRow> = emptyList(),
    val communes: List<CommuneRow> = emptyList(),
    val artisanProfile: ArtisanProfileRow? = null,
    val categories: List<CategoryRow> = emptyList(),
    val serviceAreas: List<ServiceAreaRow> = emptyList(),
    val artisanServices: List<ServiceRow> = emptyList(),
    val artisanRequests: List<ArtisanRequestRow> = emptyList(),
    val error: String? = null,
    val notice: String? = null
)

class ClientViewModel : ViewModel() {
    private val client = SupabaseClientProvider.client
    private val _state = MutableStateFlow(ClientUiState())
    val state: StateFlow<ClientUiState> = _state.asStateFlow()

    init {
        if (client.auth.currentSessionOrNull() != null) {
            _state.value = _state.value.copy(
                isAuthenticated = true,
                currentUserId = client.auth.currentUserOrNull()?.id,
                isDesignatedSupervisor = isDesignatedSupervisorAccount()
            )
            loadProfile()
            loadServices()
            loadCustomerRequests()
            loadNotifications()
            loadConversations()
        }
    }

    fun updateEmail(v: String) { _state.value = _state.value.copy(email = v, error = null, notice = null) }
    fun updatePassword(v: String) { _state.value = _state.value.copy(password = v, error = null, notice = null) }
    fun updateDisplayName(v: String) { _state.value = _state.value.copy(displayName = v, error = null) }
    fun updatePhone(v: String) { _state.value = _state.value.copy(phone = v, error = null) }
    fun setRegisterMode(v: Boolean) { _state.value = _state.value.copy(isRegisterMode = v, error = null, notice = null) }

    fun browseAsGuest() {
        _state.value = _state.value.copy(isGuest = true, error = null, notice = null)
        loadServices()
    }

    fun signIn() {
        val s = _state.value
        if (s.email.isBlank() || s.password.isBlank()) return showError("أدخل البريد الإلكتروني وكلمة المرور")
        viewModelScope.launch {
            busy(true)
            runCatching {
                client.auth.signInWith(Email) {
                    email = s.email.trim()
                    password = s.password
                }
            }.onSuccess {
                _state.value = _state.value.copy(isAuthenticated = true, isGuest = false, currentUserId = client.auth.currentUserOrNull()?.id, isDesignatedSupervisor = isDesignatedSupervisorAccount(), isLoading = false, error = null)
                loadProfile()
                loadServices()
                loadCustomerRequests()
                loadNotifications()
                loadConversations()
            }.onFailure { fail(it, "تعذر تسجيل الدخول") }
        }
    }

    fun signUp() {
        val s = _state.value
        if (s.email.isBlank() || s.password.length < 6 || s.displayName.isBlank()) {
            return showError("أدخل الاسم والبريد وكلمة مرور من 6 أحرف على الأقل")
        }
        viewModelScope.launch {
            busy(true)
            runCatching {
                client.auth.signUpWith(Email) {
                    email = s.email.trim()
                    password = s.password
                }
                val session = client.auth.currentSessionOrNull()
                val user = client.auth.currentUserOrNull()
                if (session != null && user != null) {
                    client.from("profiles").insert(
                        NewProfileRow(user.id, s.displayName.trim(), s.phone.ifBlank { null })
                    )
                    user.id
                } else {
                    null
                }
            }.onSuccess { userId ->
                if (userId != null) {
                    _state.value = _state.value.copy(
                        isAuthenticated = true,
                        currentUserId = userId,
                        isGuest = false,
                        isDesignatedSupervisor = isDesignatedSupervisorAccount(),
                        isRegisterMode = false,
                        needsProfile = false,
                        isLoading = false,
                        notice = "تم إنشاء الحساب والملف الشخصي بنجاح"
                    )
                    loadServices()
                    loadCustomerRequests()
                    loadNotifications()
                    loadConversations()
                } else {
                    _state.value = _state.value.copy(
                        isRegisterMode = false,
                        isLoading = false,
                        notice = "تم إنشاء الحساب. أكّد بريدك الإلكتروني ثم سجّل الدخول لإكمال ملفك الشخصي.",
                        error = null
                    )
                }
            }.onFailure { fail(it, "تعذر إنشاء الحساب") }
        }
    }

    fun loadProfile() {
        viewModelScope.launch {
            val userId = client.auth.currentUserOrNull()?.id ?: return@launch
            runCatching {
                client.from("profiles").select {
                    filter { eq("id", userId) }
                }.decodeList<ProfileRow>().firstOrNull()
            }.onSuccess { profile ->
                _state.value = _state.value.copy(
                    needsProfile = profile == null,
                    displayName = profile?.display_name ?: _state.value.displayName,
                    phone = profile?.phone.orEmpty(),
                    isLoading = false
                )
            }.onFailure { fail(it, "تعذر تحميل الملف الشخصي") }
        }
    }

    fun completeProfile() {
        val s = _state.value
        val userId = client.auth.currentUserOrNull()?.id ?: return showError("سجّل الدخول أولًا")
        if (s.displayName.isBlank()) return showError("أدخل الاسم الكامل")
        viewModelScope.launch {
            busy(true)
            runCatching {
                client.from("profiles").insert(
                    NewProfileRow(userId, s.displayName.trim(), s.phone.ifBlank { null })
                )
            }.onSuccess {
                _state.value = _state.value.copy(needsProfile = false, isLoading = false, notice = "تم حفظ الملف الشخصي")
                loadServices()
                loadCustomerRequests()
                loadNotifications()
                loadConversations()
            }.onFailure { fail(it, "تعذر إنشاء الملف الشخصي") }
        }
    }

    fun saveProfile() {
        viewModelScope.launch {
            val userId = client.auth.currentUserOrNull()?.id ?: return@launch
            busy(true)
            runCatching {
                client.from("profiles").update({
                    set("display_name", _state.value.displayName.trim())
                    set("phone", _state.value.phone.ifBlank { null })
                }) {
                    filter { eq("id", userId) }
                }
            }.onSuccess {
                _state.value = _state.value.copy(isLoading = false, notice = "تم حفظ الملف الشخصي", error = null)
            }.onFailure { fail(it, "تعذر حفظ الملف الشخصي") }
        }
    }

    fun loadServices() {
        viewModelScope.launch {
            busy(true)
            runCatching {
                client.from("artisan_services").select {
                    filter { eq("is_active", true) }
                }.decodeList<ServiceRow>()
            }.onSuccess {
                _state.value = _state.value.copy(services = it, isLoading = false)
            }.onFailure { fail(it, "تعذر جلب الخدمات") }
        }
    }

    fun loadConversations() {
        val userId = client.auth.currentUserOrNull()?.id ?: return
        viewModelScope.launch {
            runCatching {
                client.from("conversations").select().decodeList<ConversationRow>()
            }.onSuccess {
                _state.value = _state.value.copy(conversations = it)
            }.onFailure { fail(it, "تعذر تحميل المحادثات") }
        }
    }

    fun loadMessages(conversationId: String) {
        viewModelScope.launch {
            runCatching {
                client.from("messages").select {
                    filter { eq("conversation_id", conversationId) }
                }.decodeList<MessageRow>()
            }.onSuccess {
                _state.value = _state.value.copy(messages = it)
            }.onFailure { fail(it, "تعذر تحميل الرسائل") }
        }
    }

    fun sendMessage(conversationId: String, body: String) {
        val userId = client.auth.currentUserOrNull()?.id ?: return showError("سجّل الدخول أولًا")
        if (body.isBlank()) return
        viewModelScope.launch {
            runCatching {
                client.from("messages").insert(NewMessageRow(conversationId, userId, body.trim()))
            }.onSuccess {
                loadMessages(conversationId)
                loadNotifications()
            }.onFailure { fail(it, "تعذر إرسال الرسالة") }
        }
    }

    fun markMessageRead(messageId: String) {
        viewModelScope.launch {
            runCatching {
                client.from("messages").update({
                    set("read_at", java.time.Instant.now().toString())
                }) {
                    filter { eq("id", messageId) }
                }
            }.onSuccess {
                _state.value = _state.value.copy(
                    messages = _state.value.messages.map { message ->
                        if (message.id == messageId) message.copy(read_at = java.time.Instant.now().toString()) else message
                    }
                )
            }.onFailure { fail(it, "تعذر تحديث حالة قراءة الرسالة") }
        }
    }

    fun loadNotifications() {
        val userId = client.auth.currentUserOrNull()?.id ?: return
        viewModelScope.launch {
            runCatching {
                client.from("notifications").select {
                    filter { eq("user_id", userId) }
                }.decodeList<NotificationRow>()
            }.onSuccess {
                _state.value = _state.value.copy(notifications = it)
            }.onFailure { fail(it, "تعذر تحميل الإشعارات") }
        }
    }

    fun markNotificationRead(notificationId: String) {
        viewModelScope.launch {
            runCatching {
                client.from("notifications").update({
                    set("read_at", java.time.Instant.now().toString())
                }) {
                    filter { eq("id", notificationId) }
                }
            }.onSuccess {
                loadNotifications()
            }.onFailure { fail(it, "تعذر تحديث الإشعار") }
        }
    }

    fun loadCustomerRequests() {
        val userId = client.auth.currentUserOrNull()?.id ?: return
        viewModelScope.launch {
            runCatching {
                client.from("service_requests").select {
                    filter { eq("customer_id", userId) }
                }.decodeList<ArtisanRequestRow>()
            }.onSuccess {
                _state.value = _state.value.copy(customerRequests = it)
            }.onFailure { fail(it, "تعذر تحميل طلباتك") }
        }
    }

    fun loadCommunes() {
        if (_state.value.communes.isNotEmpty()) return
        viewModelScope.launch {
            runCatching {
                client.from("communes").select {
                    filter { eq("is_active", true) }
                }.decodeList<CommuneRow>()
            }.onSuccess {
                _state.value = _state.value.copy(communes = it)
            }.onFailure { fail(it, "تعذر تحميل قائمة البلديات") }
        }
    }

    fun createServiceRequest(artisanId: String, description: String, communeId: String?) {
        val userId = client.auth.currentUserOrNull()?.id
            ?: return showError("يجب تسجيل الدخول لطلب الخدمة")
        if (description.isBlank()) return showError("اكتب وصفًا مختصرًا لما تحتاجه")
        viewModelScope.launch {
            busy(true)
            runCatching {
                client.from("service_requests").insert(
                    NewServiceRequestRow(userId, artisanId, description.trim(), communeId)
                )
            }.onSuccess {
                _state.value = _state.value.copy(
                    isLoading = false,
                    notice = "تم إرسال طلب الخدمة إلى الحرفي",
                    error = null
                )
                loadCustomerRequests()
                loadNotifications()
                loadConversations()
            }.onFailure { fail(it, "تعذر إرسال طلب الخدمة") }
        }
    }

    fun loadArtisanDashboard() {
        val userId = client.auth.currentUserOrNull()?.id ?: return showError("سجّل الدخول أولًا")
        viewModelScope.launch {
            busy(true)
            runCatching {
                val categories = client.from("categories").select {
                    filter { eq("is_active", true) }
                }.decodeList<CategoryRow>()
                val communes = if (_state.value.communes.isNotEmpty()) _state.value.communes else {
                    client.from("communes").select {
                        filter { eq("is_active", true) }
                    }.decodeList<CommuneRow>()
                }
                val profile = client.from("artisan_profiles").select {
                    filter { eq("user_id", userId) }
                }.decodeList<ArtisanProfileRow>().firstOrNull()
                val services = if (profile == null) emptyList() else {
                    client.from("artisan_services").select {
                        filter { eq("artisan_id", userId) }
                    }.decodeList<ServiceRow>()
                }
                val requests = if (profile == null) emptyList() else {
                    client.from("service_requests").select {
                        filter { eq("artisan_id", userId) }
                    }.decodeList<ArtisanRequestRow>()
                }
                val serviceAreas = if (profile == null) emptyList() else {
                    client.from("service_areas").select {
                        filter { eq("artisan_id", userId) }
                    }.decodeList<ServiceAreaRow>()
                }
                ArtisanDashboardData(profile, categories, services, requests, serviceAreas, communes)
            }.onSuccess { (profile, categories, services, requests, serviceAreas, communes) ->
                _state.value = _state.value.copy(
                    artisanProfile = profile,
                    categories = categories,
                    communes = communes,
                    serviceAreas = serviceAreas,
                    artisanServices = services,
                    artisanRequests = requests,
                    isLoading = false
                )
            }.onFailure { fail(it, "تعذر تحميل فضاء الحرفي") }
        }
    }

    fun addServiceArea(communeId: String) {
        val userId = client.auth.currentUserOrNull()?.id ?: return showError("سجّل الدخول أولًا")
        if (communeId.isBlank()) return showError("اختر البلدية أولًا")
        viewModelScope.launch {
            busy(true)
            runCatching {
                client.from("service_areas").insert(NewServiceAreaRow(userId, communeId))
            }.onSuccess {
                _state.value = _state.value.copy(isLoading = false, notice = "تمت إضافة البلدية إلى مناطق عملك")
                loadArtisanDashboard()
            }.onFailure { fail(it, "تعذر إضافة البلدية") }
        }
    }

    fun removeServiceArea(communeId: String) {
        val userId = client.auth.currentUserOrNull()?.id ?: return showError("سجّل الدخول أولًا")
        viewModelScope.launch {
            busy(true)
            runCatching {
                client.from("service_areas").delete {
                    filter {
                        eq("artisan_id", userId)
                        eq("commune_id", communeId)
                    }
                }
            }.onSuccess {
                _state.value = _state.value.copy(isLoading = false, notice = "تم حذف البلدية من مناطق عملك")
                loadArtisanDashboard()
            }.onFailure { fail(it, "تعذر حذف البلدية") }
        }
    }

    fun becomeArtisan(bio: String, categoryId: String?) {
        val userId = client.auth.currentUserOrNull()?.id ?: return showError("سجّل الدخول أولًا")
        viewModelScope.launch {
            busy(true)
            runCatching {
                client.from("artisan_profiles").insert(NewArtisanProfileRow(userId, category_id = categoryId, bio = bio.ifBlank { null }))
            }.onSuccess {
                _state.value = _state.value.copy(isLoading = false, notice = "تم إنشاء ملفك الحرفي")
                loadArtisanDashboard()
            }.onFailure { fail(it, "تعذر إنشاء ملف الحرفي") }
        }
    }

    fun publishService(title: String, description: String, minPrice: String, maxPrice: String) {
        val userId = client.auth.currentUserOrNull()?.id ?: return showError("سجّل الدخول أولًا")
        if (title.isBlank()) return showError("أدخل اسم الخدمة")
        val min = minPrice.toDoubleOrNull()
        val max = maxPrice.toDoubleOrNull()
        if (minPrice.isNotBlank() && min == null || maxPrice.isNotBlank() && max == null) {
            return showError("أدخل سعرًا رقميًا صحيحًا")
        }
        if (min != null && max != null && max < min) return showError("السعر الأعلى يجب ألا يقل عن السعر الأدنى")
        viewModelScope.launch {
            busy(true)
            runCatching {
                client.from("artisan_services").insert(
                    NewServiceRow(userId, title.trim(), description.ifBlank { null }, min, max)
                )
            }.onSuccess {
                _state.value = _state.value.copy(isLoading = false, notice = "تم نشر الخدمة")
                loadArtisanDashboard()
                loadServices()
            }.onFailure { fail(it, "تعذر نشر الخدمة") }
        }
    }

    fun updateArtisanRequestStatus(requestId: String, status: String) {
        viewModelScope.launch {
            busy(true)
            runCatching {
                client.from("service_requests").update({ set("status", status) }) {
                    filter { eq("id", requestId) }
                }
            }.onSuccess {
                _state.value = _state.value.copy(isLoading = false, notice = "تم تحديث حالة الطلب")
                loadArtisanDashboard()
            }.onFailure { fail(it, "تعذر تحديث الطلب") }
        }
    }

    fun syncSession() {
        val user = client.auth.currentUserOrNull()
        if (client.auth.currentSessionOrNull() == null || user == null) {
            _state.value = ClientUiState()
        } else {
            _state.value = _state.value.copy(
                isAuthenticated = true,
                isGuest = false,
                currentUserId = user.id,
                isDesignatedSupervisor = isDesignatedSupervisorAccount()
            )
            loadProfile()
            loadServices()
            loadCustomerRequests()
            loadNotifications()
            loadConversations()
        }
    }

    fun signOut() {
        viewModelScope.launch {
            runCatching { client.auth.signOut() }
            _state.value = ClientUiState()
        }
    }

    private fun isDesignatedSupervisorAccount(): Boolean =
        client.auth.currentUserOrNull()?.email.equals("laminedz.19@gmail.com", ignoreCase = true)

    private fun busy(v: Boolean) { _state.value = _state.value.copy(isLoading = v, error = null, notice = null) }
    private fun showError(message: String) { _state.value = _state.value.copy(error = message, notice = null) }
    private fun fail(error: Throwable, fallback: String) {
        _state.value = _state.value.copy(isLoading = false, error = error.message ?: fallback, notice = null)
    }
}
