package org.novaflare.crash;

import android.app.Activity;
import android.app.AlertDialog;
import android.content.DialogInterface;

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
						AlertDialog dialog = new AlertDialog.Builder(activity)
							.setTitle("NovaFlare Engine - Error")
							.setMessage(message)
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
}
