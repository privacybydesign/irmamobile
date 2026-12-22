package foundation.privacybydesign.yivi_core.plugins.privacy_screen;

import android.content.Context;
import android.content.res.Configuration;
import android.graphics.Canvas;
import android.graphics.Color;
import android.graphics.Matrix;
import android.graphics.Paint;
import android.graphics.Path;
import android.graphics.drawable.Drawable;
import android.os.Build;
import android.view.View;
import android.view.WindowInsets;

/**
 * What the app shows in place of itself while it is not the one in use: the
 * lock screen's colour, a crossed-out eye in a blue circle, and the logo small
 * at the bottom. The same picture as the iOS cover (PrivacyMarkView in
 * PrivacyScreenPlugin.swift); the sizes are its points, as dp.
 */
class PrivacyCoverView extends View {
    private static final float CIRCLE = 112, ICON = 60, LOGO_WIDTH = 136, LOGO_HEIGHT = 96, LOGO_BOTTOM = 40;

    private final Paint paint = new Paint(Paint.ANTI_ALIAS_FLAG);
    private final Path outline = new Path(), cut = new Path(), line = new Path();
    private int color = Color.WHITE;
    private Drawable logo;
    private boolean logoIsDark;

    PrivacyCoverView(Context context) {
        super(context);
        paint.setStrokeCap(Paint.Cap.ROUND);
        paint.setStrokeJoin(Paint.Join.ROUND);
        // Drawn on a 24 grid, as the design's icon.
        outline.moveTo(2.6f, 12);
        outline.cubicTo(4.6f, 8.1f, 8, 5.8f, 12, 5.8f);
        outline.cubicTo(16, 5.8f, 19.4f, 8.1f, 21.4f, 12);
        outline.cubicTo(19.4f, 15.9f, 16, 18.2f, 12, 18.2f);
        outline.cubicTo(8, 18.2f, 4.6f, 15.9f, 2.6f, 12);
        outline.close();
        // The line through the eye, and under it a wider one in the circle's
        // colour that cuts the eye open around it.
        cut.moveTo(4.5f, 3.8f);
        cut.lineTo(19.5f, 20.2f);
        line.moveTo(5, 4.3f);
        line.lineTo(19, 19.7f);
        // Taps do not reach the app under the cover.
        setClickable(true);
    }

    /** The colour of the cover: the background of the lock screen. */
    void setColor(int color) {
        this.color = color;
        invalidate();
    }

    private boolean dark() {
        return Color.luminance(color) < 0.5f;
    }

    /** The logo's own light or dark drawing, after the cover and not the system. */
    private Drawable logo() {
        boolean dark = dark();
        if (logo != null && logoIsDark == dark) return logo;
        Context context = getContext();
        int id = context.getResources().getIdentifier("splash", "drawable", context.getPackageName());
        if (id == 0) return null;
        Configuration configuration = new Configuration(context.getResources().getConfiguration());
        configuration.uiMode = (configuration.uiMode & ~Configuration.UI_MODE_NIGHT_MASK)
                | (dark ? Configuration.UI_MODE_NIGHT_YES : Configuration.UI_MODE_NIGHT_NO);
        logo = context.createConfigurationContext(configuration).getDrawable(id);
        logoIsDark = dark;
        return logo;
    }

    @Override
    protected void onDraw(Canvas canvas) {
        float dp = getResources().getDisplayMetrics().density;
        boolean dark = dark();
        // Yivi's sky blue under its link blue; in the dark a navy under a
        // light blue.
        int fill = dark ? 0xFF16304D : 0xFFCFE4EF;
        int ink = dark ? 0xFFB9DBF2 : 0xFF1D4E89;

        canvas.drawColor(color);
        float cx = getWidth() / 2f, cy = getHeight() / 2f;
        paint.setStyle(Paint.Style.FILL);
        paint.setColor(fill);
        canvas.drawCircle(cx, cy, CIRCLE / 2 * dp, paint);

        float scale = ICON / 24 * dp;
        canvas.save();
        canvas.translate(cx - ICON / 2 * dp, cy - ICON / 2 * dp);
        canvas.scale(scale, scale);
        paint.setStyle(Paint.Style.STROKE);
        paint.setColor(ink);
        paint.setStrokeWidth(2.2f);
        canvas.drawPath(outline, paint);
        canvas.drawCircle(12, 12, 2.7f, paint);
        paint.setColor(fill);
        paint.setStrokeWidth(5.6f);
        canvas.drawPath(cut, paint);
        paint.setColor(ink);
        paint.setStrokeWidth(2.2f);
        canvas.drawPath(line, paint);
        canvas.restore();

        Drawable logo = logo();
        if (logo == null || logo.getIntrinsicWidth() <= 0 || logo.getIntrinsicHeight() <= 0) return;
        // Whole within its box, above the navigation bar.
        float fit = Math.min(LOGO_WIDTH * dp / logo.getIntrinsicWidth(), LOGO_HEIGHT * dp / logo.getIntrinsicHeight());
        float width = logo.getIntrinsicWidth() * fit, height = logo.getIntrinsicHeight() * fit;
        float boxBottom = getHeight() - bottomInset() - LOGO_BOTTOM * dp;
        float top = boxBottom - LOGO_HEIGHT * dp + (LOGO_HEIGHT * dp - height) / 2;
        logo.setBounds((int) (cx - width / 2), (int) top, (int) (cx + width / 2), (int) (top + height));
        logo.draw(canvas);
    }

    private int bottomInset() {
        WindowInsets insets = getRootWindowInsets();
        if (insets == null) return 0;
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            return insets.getInsets(WindowInsets.Type.systemBars()).bottom;
        }
        return insets.getSystemWindowInsetBottom();
    }
}
