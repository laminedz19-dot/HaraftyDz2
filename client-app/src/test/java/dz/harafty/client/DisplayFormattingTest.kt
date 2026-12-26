package dz.harafty.client

import org.junit.Assert.assertEquals
import org.junit.Test

class DisplayFormattingTest {
    @Test
    fun formatsPriceRanges() {
        assertEquals("1000 – 2000 دج", formatPrice(1000.0, 2000.0))
        assertEquals("ابتداءً من 500 دج", formatPrice(500.0, null))
        assertEquals("السعر عند الطلب", formatPrice(null, null))
    }

    @Test
    fun localizesKnownRequestStatuses() {
        assertEquals("قيد الانتظار", requestStatusLabel("pending"))
        assertEquals("مقبول", requestStatusLabel("accepted"))
        assertEquals("قيد التنفيذ", requestStatusLabel("in_progress"))
        assertEquals("مكتمل", requestStatusLabel("completed"))
        assertEquals("مرفوض", requestStatusLabel("rejected"))
        assertEquals("ملغي", requestStatusLabel("cancelled"))
    }

    @Test
    fun preservesUnknownRequestStatuses() {
        assertEquals("custom_status", requestStatusLabel("custom_status"))
    }
}
