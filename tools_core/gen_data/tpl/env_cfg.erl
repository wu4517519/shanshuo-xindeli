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
       ,{proc_num, 3}              
       %% 数据目录
       ,{data_dir, "../../docs/trunk/xml/"}       
       %% 服务端数据生成目录
       ,{srv_path, "../../server/src/mod/data/"}       
       %% 服务端hrl生成目录
       ,{inc_path, "../../server/inc/"}       
       %% 客户端数据生成目录
       ,{cli_path, "../../client/src/config/"}       
       %% php数据生成目录
       ,{php_path, "out/"}       
       %% xml数据模板生成目录
       ,{temp_path, "template/"}       
    ].

