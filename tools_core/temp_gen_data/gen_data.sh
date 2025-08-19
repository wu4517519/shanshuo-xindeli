#/bin/bash
# ---------------------------------------------------------
# 配置数据生成工具
# @author whjing2011@gmail.com
# ---------------------------------------------------------

if [ "" == "$ROOT" ]; then
    if [ -f ../dev.sh ]; then
        ../dev.sh $@
        exit 0
    else
        echo -e "\e[91m>>\e[0;0m 此脚本必须通过tools/dev.sh调用才能正常工作"
        exit 1
    fi
fi

DOC[make_gen_data_py]="编译py脚本"
fun_make_gen_data_py(){
    cd ${ROOT}/tools_core/temp_gen_data/
    python -m py_compile gen_data.py
    cp -rf gen_data.pyc ../../tools/ebin/
    rm -rf gen_data.pyc
    echo "tools/ebin/gen_data.pyc"
}

DOC[temp_gen_data_demo]="生成目标数据配置文件demo"
fun_temp_gen_data_demo(){
    cd ${ROOT}/tools_core/temp_gen_data/
    if [ ! -d upload_file ]; then
        echo "环境配置存在问题"
        exit 1
    fi
    lock_check "temp_gen_data"
    fun_option $@
    option="$option++[{srv_path,\"upload_file/server_dbin/\"},{cli_path,\"upload_file/client_config_luac/\"},{inc_path,\"out/\"}]"
    $ERL -noshell -pa "${ROOT}/tools_core/ebin" -pa "./ebin" -eval "make:all(),gen_data:gen_demo($1,$option)" -s c q
    lock_release "temp_gen_data"
}

DOC[temp_gen_data]="生成目标数据配置文件"
fun_temp_gen_data(){
    cd ${ROOT}/tools_core/temp_gen_data/
    if [ ! -d upload_file ]; then
        echo "环境配置存在问题"
        exit 1
    fi
    if [ "$CLI_KEY" == "" ] || [ "$CLI_SIGN" == "" ] || [ ! -f $ROOT/client_pack/pack_files/pack_files.php ]; then
        echo "环境异常"
        exit 1
    fi
    lock_check "temp_gen_data"
    fun_option $@
    $ERL -noshell -pa "${ROOT}/tools_core/ebin" -pa "./ebin" -eval "make:all(),gen_data:gen($1,$option)" -s c q
    php "$ROOT/client_pack/pack_files/pack_files.php" -i temp_cli_config -o upload_file/client_config_luac -ek $CLI_KEY -es $CLI_SIGN
    python $ROOT/client_pack/pack_tools/pack.py rename upload_file/client_config_luac
    cd upload_file
    cat > Emakefile <<EOF
{
	[
         '$ROOT/tools_core/temp_gen_data/temp_erl_data/*'
	]
	,[
		{hipe, [o3]}
		,encrypt_debug_info
		,{i, "inc"}
		,{i, "$ROOT/server/inc"}
		,{outdir, "./server_dbin"}
        ,{parse_transform, lager_transform}
	]
}.
EOF
    ${ERL} -pa ${ROOT}/server/cbin -noshell -make
    lock_release "temp_gen_data"
}

DOC[temp_gen_xml]="生成数据文件 XML"
fun_temp_gen_xml(){
    cd ${ROOT}/tools_core/temp_gen_data/
    if [ ! -f upload_file/cfg/$1.erl ]; then
        echo "gen_xml_fail"
        exit
    fi
    fun_option $@
    $ERL -noshell -pa "${ROOT}/tools_core/ebin" -pa "./ebin" -eval "make:all(), gen_xml:gen($1,$option)" -s c q
}

DOC[temp_gen_data_cfg]="生成新数据文件gen_data/cfg/*.erl"
fun_temp_gen_data_cfg(){
    cd ${ROOT}/tools_core/temp_gen_data/
    mod=$1
    if [ ! -d upload_file ]; then
        echo "环境配置存在问题"
        exit 1
    elif [ -f $ROOT/tools/gen_data/cfg/${mod}.erl ] || [ -f $ROOT/tools_core/gen_data/cfg/${mod}.erl ]; then
        echo "配置已存在"
        exit 1
    fi
    fun_option $@
    $ERL -noshell -pa "${ROOT}/tools_core/ebin" -pa "./ebin" -eval "gen_data_file:gen_cfg(${mod},$option)" -s c q
    cp -rf cfg/${mod}.erl upload_file/cfg/
    rm -rf cfg/${mod}.erl
}

DOC[temp_gen_data_init]="temp_gen_data环境初始化"
fun_temp_gen_data_init(){
    cd ${ROOT}/tools_core/temp_gen_data/
    mkdir -p temp_erl_data temp_erl_inc temp_cli_config cfg
    rm -f tpl
    ln -s $ROOT/tools_core/gen_data/tpl ./
    rm -f upload_file
    ln -s $ROOT/web/dev.app/var/upload_file ./

    cd ../../web/dev.app/var 
    mkdir -p upload_file/server_dbin
    mkdir -p upload_file/temp_xml
    mkdir -p upload_file/client_config_luac
    mkdir -p upload_file/inc
    mkdir -p upload_file/tpl
    mkdir -p upload_file/cfg
    chown www:www -R upload_file
}

## 长参数处理
## --lang=cn --encoding=unicode --srv_path=xxx --cli_path=xxx --php_path=xxx --data_dir=xxx --proc_num=1 --mod=all
## -l cn -e unicode -s xxx -c xxx -p xxx -d xxx -n1 -mall
fun_option(){
    mkdir -p ebin out
    TEMP=`getopt -o l:e:d:s:c:p:n:m: --long lang:,encoding:,data_dir:,srv_path:,cli_path:,php_path:,proc_num:,mod: -- "$@" 2>/dev/null`
    eval set -- "$TEMP"
    option="[{author,<<\"$AUTHOR\">>}"
    while true : 
    do
        [ -z "$1" ] && break;
        arg=$1
        shift
        case "$arg" in
            -l|--lang) 
                option=$option",{lang,$1}"
                shift;;
            -e|--encoding) 
                option=$option",{encoding,$1}"
                shift;;
            -m|--mod) 
                option=$option",{mod,$1}"
                shift;;
            -n|--proc_num) 
                option=$option",{proc_num,$1}"
                shift;;
            -d|--data_dir) 
                option=$option",{data_dir,\"$1\"}"
                shift;;
            -s|--srv_path) 
                option=$option",{srv_path,\"$1\"}"
                shift;;
            -c|--cli_path) 
                option=$option",{cli_path,\"$1\"}"
                shift;;
            -p|--php_path) 
                option=$option",{php_path,\"$1\"}"
                shift;;
            *) 
                ;;
        esac
    done
    option=$option"]"
    echo "参数信息===>$option"
}
