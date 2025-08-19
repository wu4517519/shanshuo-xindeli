#!/usr/bin/env bash
#-------------------------------------------------
# 服务端相关开发工具
#-------------------------------------------------

if [ "" == "$ROOT" ]; then
    if [ -f ../tools/dev.sh ]; then
        ../tools/dev.sh $@
        exit 0
    else
        echo -e "\e[91m>>\e[0;0m 此脚本必须通过tools/dev.sh调用才能正常工作"
        exit 1
    fi
fi

DOC[srv_cmake_mod]="编译服务器核心模块源码"
fun_srv_cmake_mod(){
    INFO "正在编译服务端核心模块源码，使用编译参数: [] (编译参数可在\e[92mcfg.ini\e[0;0m中修改) ..."
    cd ${ROOT}/server_core_mod || exit 1
    mkdir -p ${ROOT}/server/mbin
    mkdir -p ${ROOT}/server/dbin
    mkdir -p ${ROOT}/server/ebin
    # rm -rf ${ROOT}/server/dbin/*.beam
    start_time=$(date +%s)
    cd ${ROOT}/server_core_mod
    # paths=$(find src -type d -exec echo \ \ \ \ \ \ \ \ ,\'{}/*\' \;)
    # paths=$(find src -type d | xargs -I {} echo "        ,'{}/*'")
    if [ "$1" != "" ]; then
        paths=",'src/mod/$1/*'"
    else
        paths=$(find src -type d | awk '{print "        ,'\''"$0"/*'\''" }')
    fi
    cat > Emakefile <<EOF
{
	[
        '*'
${paths}
	]
	,[
		{hipe, [o3]}
		,encrypt_debug_info
		%% ,debug_info
		,{i, "../server/inc"}
		,{i, "inc"}
		,{outdir, "../server/mbin"}
        ,{parse_transform, lager_transform}
        | [${ERL_MAKE_PARAM}]
	]
}.
EOF
    ${ERL} -pa ${ROOT}/server/cbin -noshell -make
    if $(in_cygwin); then
        yes|cp -f ${ROOT}/server/mbin/* ${ROOT}/server/ebin/
    else
        rsync -avH --progress ${ROOT}/server/mbin/ ${ROOT}/server/ebin/
    fi
    INFO "编译服务端核心模块源码完成:$(expr `date +%s` - $start_time)"
}
