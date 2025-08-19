#!/usr/bin/env python
#coding:utf8
#-----------------------------------------------------
# 翻译打包实现
#
# @author whjing2012@gmail.com
#-----------------------------------------------------
from poster.encode import multipart_encode
import urllib2
import sys
from urllib2 import Request, urlopen, URLError, HTTPError
from poster.encode import multipart_encode
from poster.streaminghttp import register_openers
import re
import os

http_host="http://cdn.demo.zsyz.shiyuegame.com/dev/index.php"

# 获取文件内容
def get_file_content(filepath):
    filestr=""
    if os.path.isfile(filepath):
        f = open(filepath, "r")
        filestr = f.read().decode('utf-8')
        f.close()
    return filestr

# web访问
def fun_web_req(request):
    try:
        response = urllib2.urlopen(request)
        ret = response.read()
        print ret
        return ret
    except URLError,e:
        print e.reason
        print e.code
        return "false"

# web下载处理
def fun_web_download(url, savepath):
    f = urllib2.urlopen(url) 
    with open(savepath, "wb") as code:
        code.write(f.read())
        print("download savepath:", savepath)
  
# 上传配置文件
def fun_upcfg(RootDir, Mod):
    cfgfile = RootDir + "/tools/gen_data/cfg/" + Mod + ".erl"
    filestr = get_file_content(cfgfile)
    fun_upfile(RootDir + "/tools/gen_data/cfg/" + Mod + ".erl", "cfg")
    fun_upfile(RootDir + "/tools/gen_data/tpl/" + Mod + ".erl", "tpl")
    fun_upfile(RootDir + "/tools/gen_data/tpl/" + Mod + ".lua", "tpl")

    hrl_list = re.findall(r"([a-z_A-Z]+\.hrl)", filestr)
    for hrl in hrl_list:
        if hrl != "data_config.hrl" and hrl != "common.hrl" and hrl != "map.hrl":
            fun_upfile(RootDir + "/server/inc/" + hrl, "hrl")
    tpl_list = re.findall(r"lua_name.*=.*([a-z_A-Z0-9]+)", filestr)
    for tpl in tpl_list:
        if tpl != Mod :
            fun_upfile(RootDir + "/tools/gen_data/tpl/" + tpl + ".lua", "tpl")
    tpl_list = re.findall(r"lua_name.*=.*([a-z_A-Z0-9]+)", filestr)
    for tpl in tpl_list:
        if tpl != Mod :
            fun_upfile(RootDir + "/tools/gen_data/tpl/" + tpl + ".erl", "tpl")
    return filestr

def fun_upfile(filepath, ftype):
    if not os.path.isfile(filepath):
        return
    print("upfile===>>", filepath, ftype)
    f=open(filepath, "rb")
    # headers 包含必须的 Content-Type 和 Content-Length
    # datagen 是一个生成器对象，返回编码过后的参数
    datagen, headers = multipart_encode({"myFile": f})
    # 创建请求对象
    request = urllib2.Request(http_host + "/tools/upload_file?type="+ftype, datagen, headers)
    return fun_web_req(request)

# 下载beam文件
def fun_down_beam(RootDir, Mod):
    if not os.path.isdir(RootDir + "/server/dbin"):
        return False
    url = http_host + "/tools/web_get_beam?mod="+Mod
    print("doing fun_down_beam", Mod)
    return fun_web_download(url, RootDir + "/server/dbin/" + Mod + ".beam")

# 下载lua文件
def fun_down_luac(RootDir, Mod):
    if not os.path.isdir(RootDir + "/client/src/config"):
        return False
    url = http_host + "/tools/web_get_luac?mod="+Mod
    print("doing fun_down_luac", Mod)
    return fun_web_download(url, RootDir + "/client/src/config/" + Mod + ".luac")

# 生成文件
def fun_gen_data(RootDir, Mod):
    filestr = fun_upcfg(RootDir, Mod)
    request = urllib2.Request(http_host + "/tools/web_gen_data?mod="+Mod)
    gen_data_ret = fun_web_req(request)
    tpl_list = re.findall(r"temp_erl_data\/([a-z_A-Z0-9]+)\.erl", gen_data_ret)
    for tpl in list(set(tpl_list)):
        fun_down_beam(RootDir, tpl)
    tpl_list = re.findall(r"temp_cli_config\/([a-z_A-Z0-9]+)\.lua", gen_data_ret)
    for tpl in tpl_list:
        fun_down_luac(RootDir, tpl)

# 下载demo文件erl
def fun_down_demo_erl(RootDir, Mod):
    if not os.path.isdir(RootDir + "/server/dbin"):
        return False
    if not os.path.isdir(RootDir + "/tools/gen_data/out"):
        return False
    url = http_host + "/tools/web_get_demo_erl?mod="+Mod
    print("doing fun_down_demo_erl", Mod)
    return fun_web_download(url, RootDir + "/tools/gen_data/out/" + Mod + ".erl")

# 下载demo文件lua
def fun_down_demo_lua(RootDir, Mod):
    if not os.path.isdir(RootDir + "/client/src/config"):
        return False
    if not os.path.isdir(RootDir + "/tools/gen_data/out"):
        return False
    url = http_host + "/tools/web_get_demo_lua?mod="+Mod
    print("doing fun_down_demo_lua", Mod)
    return fun_web_download(url, RootDir + "/tools/gen_data/out/" + Mod + ".lua")

# 生成文件
def fun_gen_data_demo(RootDir, Mod):
    filestr = fun_upcfg(RootDir, Mod)
    request = urllib2.Request(http_host + "/tools/web_gen_data_demo?mod="+Mod)
    gen_data_ret = fun_web_req(request)
    tpl_list = re.findall(r"server_dbin\/([a-z_A-Z0-9]+)\.erl", gen_data_ret)
    for tpl in list(set(tpl_list)):
        fun_down_demo_erl(RootDir, tpl)
    tpl_list = re.findall(r"client_config_luac\/([a-z_A-Z0-9]+)\.lua", gen_data_ret)
    for tpl in tpl_list:
        fun_down_demo_lua(RootDir, tpl)

# 下载测试环境配置
def fun_get_dev_data(RootDir, Mod):
    if os.path.isfile(RootDir + "/server/dbin/" + Mod + ".beam"):
        url = http_host + "/tools/web_get_dev_beam?mod="+Mod
        print("doing down_dev_beam", Mod)
        fun_web_download(url, RootDir + "/server/dbin/" + Mod + ".beam")
    if os.path.isfile(RootDir + "/client/src/config/" + Mod + ".luac"):
        url = http_host + "/tools/web_get_dev_luac?mod="+Mod
        print("doing down_dev_luac", Mod)
        fun_web_download(url, RootDir + "/client/src/config/" + Mod + ".luac")

# 生成文件配置模块
def fun_gen_data_cfg(RootDir, Mod):
    url = http_host + "/tools/web_gen_data_cfg?mod="+Mod
    print("doing fun_gen_data_cfg", Mod)
    return fun_web_download(url, RootDir + "/tools/gen_data/cfg/" + Mod + ".erl")

# 生成文件配置XML
def fun_gen_xml(RootDir, Mod):
    fun_upcfg(RootDir, Mod)
    url = http_host + "/tools/web_gen_xml?mod="+Mod
    print("doing fun_gen_xml", Mod)
    return fun_web_download(url, RootDir + "/tools/gen_data/template/" + Mod + ".xml")

# 帮助输出
def fun_help():
    print("gen_data_cfg RootDir Mod")
    print("gen_data RootDir Mod")
    print("gen_data_demo RootDir Mod")
    print("gen_xml RootDir Mod")
    print("get_dev_data RootDir Mod")
    exit()

if len(sys.argv) < 2: fun_help

register_openers()
cmd = sys.argv[1]
if(cmd == "gen_data_cfg" and len(sys.argv) >= 4) : fun_gen_data_cfg(sys.argv[2], sys.argv[3])
if(cmd == "gen_data" and len(sys.argv) >= 4) : fun_gen_data(sys.argv[2], sys.argv[3])
if(cmd == "gen_data_demo" and len(sys.argv) >= 4) : fun_gen_data_demo(sys.argv[2], sys.argv[3])
if(cmd == "gen_xml" and len(sys.argv) >= 4) : fun_gen_xml(sys.argv[2], sys.argv[3])
if(cmd == "get_dev_data" and len(sys.argv) >= 4) : fun_get_dev_data(sys.argv[2], sys.argv[3])
else : fun_help
