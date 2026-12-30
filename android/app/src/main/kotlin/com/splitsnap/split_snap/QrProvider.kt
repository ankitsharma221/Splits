package com.splitsnap.split_snap

import androidx.core.content.FileProvider

/** Lets the chosen UPI app read the one QR picture we send it. */
class QrProvider : FileProvider(R.xml.qr_paths)
