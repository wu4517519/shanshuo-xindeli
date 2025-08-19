package com.game.core;

import java.io.File;

import android.os.Environment;
import android.os.StatFs;

public class ApiForCocos2d {

	private static ApiForCocos2d instance;

	public static ApiForCocos2d getInstance() {
		if (instance == null) {
			instance = new ApiForCocos2d();
		}
		return instance;
	}

	/**
	 * 获取手机内部剩余存储空间
	 * 
	 * @return
	 */
	@SuppressWarnings("deprecation")
	public static long freeSpace() {
		try {
			File path = Environment.getDataDirectory();
			StatFs stat = new StatFs(path.getPath());
			long blockSize = stat.getBlockSize();
			long availableBlocks = stat.getAvailableBlocks();
			return availableBlocks * blockSize / 1024; 
		} catch (Exception e) {
			return 0;
		}
	}

	/**
	 * 获取手机内部总的存储空间
	 * 
	 * @return
	 */
	@SuppressWarnings("deprecation")
	public static long totalSpace() {
		try {
			File path = Environment.getDataDirectory();
			StatFs stat = new StatFs(path.getPath());
			long blockSize = stat.getBlockSize();
			long totalBlocks = stat.getBlockCount();
			return totalBlocks * blockSize / 1024;
		} catch (Exception e) {
			return 0;
		}
	}

}
