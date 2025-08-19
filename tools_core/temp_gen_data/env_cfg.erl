%%----------------------------------------------------
% 数据生成工具环境配置信息
%% @author whjing2011@gmail.com
%%----------------------------------------------------
-module(env_cfg).
-export([
    get/1
]).

%% @doc 获取环境参数
-spec get(cn|jp|zh_tw|atom()) -> list().
get(_) ->
    [
       {encoding, unicode}
       %% 模式 all | erl | cli
       ,{mod, all}              
       %% 进程数
       ,{proc_num, 1}              
       %% 数据目录
       ,{data_dirs, [
             "../../docs/trunk/xml_gy/core/"
             ,"../../docs/trunk/xml_gy/core_s/"
             ,"../../docs/trunk/xml_gy/"
             ,"../../docs_vm/trunk/xml_gy/core/"
             ,"../../docs_vm/trunk/xml_gy/core_s/"
             ,"../../docs_vm/trunk/xml_gy/"
        ]}
       %% 服务端数据生成目录
       ,{srv_path, "./temp_erl_data/"}       
       %% 服务端hrl生成目录
       ,{inc_path, "./temp_erl_inc/"}       
       %% 客户端数据生成目录
       ,{cli_path, "./temp_cli_config/"}       
       %% php数据生成目录
       ,{php_path, "out/"}       
       %% xml数据模板生成目录
       %% ,{temp_path, "template/"}       
       ,{temp_path, "./upload_file/temp_xml/"}
    ].

