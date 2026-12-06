package org.novaflare.crash;

import android.app.Activity;
import android.app.AlertDialog;
import android.content.Context;
import android.content.DialogInterface;
import android.graphics.Color;
import android.graphics.drawable.GradientDrawable;
import android.util.TypedValue;
import android.view.View;
import android.view.Window;
import android.widget.Button;
import android.widget.LinearLayout;
import android.widget.ScrollView;
import android.widget.TextView;

import java.nio.charset.StandardCharsets;
import java.util.concurrent.CountDownLatch;
import java.util.concurrent.TimeUnit;
import java.util.concurrent.atomic.AtomicBoolean;

import org.haxe.extension.Extension;

/**
 * Displays the final native-crash message on Android's UI thread while the
 * faulting hxcpp thread waits. The native handler re-raises the fatal signal
 * only after the player confirms the dialog (or after the safety timeout).
 */
public final class NativeCrashDialog
{
	private NativeCrashDialog() {}

	public static boolean showAndWait(final byte[] detail)
	{
		final Activity activity = Extension.mainActivity;
		if (activity == null || activity.isFinishing())
			return false;

		final CountDownLatch dismissed = new CountDownLatch(1);
		final AtomicBoolean confirmed = new AtomicBoolean(false);
		final String message = (detail == null || detail.length == 0)
			? "游戏发生错误。\nThe game encountered an error."
			: new String(detail, StandardCharsets.UTF_8);

		try
		{
			activity.runOnUiThread(new Runnable()
			{
				@Override
				public void run()
				{
					try
					{
						final AlertDialog.Builder builder = new AlertDialog.Builder(
							activity, android.R.style.Theme_Material_Dialog_Alert);
						AlertDialog dialog = builder
							.setTitle("NovaFlare Engine - Error")
							.setView(createMessageView(builder.getContext(), message))
							.setCancelable(false)
							.setPositiveButton("确定 / OK", new DialogInterface.OnClickListener()
							{
								@Override
								public void onClick(DialogInterface source, int which)
								{
									confirmed.set(true);
									dismissed.countDown();
								}
							})
							.create();

						dialog.setCanceledOnTouchOutside(false);
						dialog.setOnDismissListener(new DialogInterface.OnDismissListener()
						{
							@Override
							public void onDismiss(DialogInterface source)
							{
								dismissed.countDown();
							}
						});
						dialog.show();
						applyDialogTheme(dialog);
					}
					catch (Throwable error)
					{
						dismissed.countDown();
					}
				}
			});

			return dismissed.await(60, TimeUnit.SECONDS) && confirmed.get();
		}
		catch (Throwable error)
		{
			return false;
		}
	}

	private static View createMessageView(Context context, String message)
	{
		final TextView text = new TextView(context);
		text.setText(message);
		text.setTextIsSelectable(true);
		text.setTextSize(TypedValue.COMPLEX_UNIT_SP, 16);
		text.setTextColor(Color.WHITE);
		text.setPadding(dp(context, 18), dp(context, 8), dp(context, 18), dp(context, 8));

		final ScrollView scroll = new ScrollView(context);
		scroll.setFillViewport(true);
		scroll.setOverScrollMode(View.OVER_SCROLL_NEVER);
		scroll.addView(text);

		final LinearLayout content = new LinearLayout(context);
		content.setOrientation(LinearLayout.VERTICAL);
		content.addView(scroll, new LinearLayout.LayoutParams(
			LinearLayout.LayoutParams.MATCH_PARENT, 300 + dp(context, 16)));
		return content;
	}

	private static void applyDialogTheme(AlertDialog dialog)
	{
		final Window window = dialog.getWindow();
		if (window != null)
		{
			// Match AndroidTools' private dialog gradient without calling its blocking dialog API.
			final GradientDrawable background = new GradientDrawable(
				GradientDrawable.Orientation.TL_BR, new int[]{0xFF486C8F, 0xFFAE768A});
			background.setCornerRadius(50f);
			window.setBackgroundDrawable(background);
		}

		final Button confirm = dialog.getButton(DialogInterface.BUTTON_POSITIVE);
		if (confirm != null)
			confirm.setTextColor(0xFF145DA6);
	}

	private static int dp(Context context, int value)
	{
		return Math.round(value * context.getResources().getDisplayMetrics().density);
	}
}
