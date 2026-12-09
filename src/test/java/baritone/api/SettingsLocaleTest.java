/*
 * This file is part of Baritone.
 *
 * Baritone is free software: you can redistribute it and/or modify
 * it under the terms of the GNU Lesser General Public License as published by
 * the Free Software Foundation, either version 3 of the License, or
 * (at your option) any later version.
 *
 * Baritone is distributed in the hope that it will be useful,
 * but WITHOUT ANY WARRANTY; without even the implied warranty of
 * MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE. See the
 * GNU Lesser General Public License for more details.
 *
 * You should have received a copy of the GNU Lesser General Public License
 * along with Baritone. If not, see <https://www.gnu.org/licenses/>.
 */

package baritone.api;

import baritone.api.utils.SettingsUtil;
import net.minecraft.SharedConstants;
import net.minecraft.server.Bootstrap;
import org.junit.After;
import org.junit.Before;
import org.junit.BeforeClass;
import org.junit.Test;

import java.util.Locale;

import static org.junit.Assert.assertFalse;
import static org.junit.Assert.assertSame;
import static org.junit.Assert.assertTrue;

public class SettingsLocaleTest {

    private Locale original;

    @BeforeClass
    public static void bootstrap() {
        SharedConstants.tryDetectVersion();
        Bootstrap.bootStrap();
    }

    @Before
    public void useTurkishLocale() {
        // In Turkish, "I".toLowerCase() is a dotless i, so any case folding done with the
        // default locale produces names that the Locale.US lookups in the commands never find.
        original = Locale.getDefault();
        Locale.setDefault(Locale.forLanguageTag("tr-TR"));
    }

    @After
    public void restoreLocale() {
        Locale.setDefault(original);
    }

    @Test
    public void settingNamesAreFoldedWithAStableLocale() {
        Settings settings = new Settings();

        assertTrue(settings.byLowerName.containsKey("allowinventory"));
        assertSame(settings.allowInventory, settings.byLowerName.get("allowinventory"));
        assertFalse(settings.byLowerName.containsKey("allow\u0131nventory"));

        SettingsUtil.parseAndApply(settings, "allowinventory", "true");
        assertTrue(settings.allowInventory.value);
    }
}
