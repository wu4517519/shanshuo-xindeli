%%----------------------------------------------------
%% @doc 合服相关
%% 
%% @author shawn 
%% @end
%%----------------------------------------------------

%% 数据库
-define(merge_target, merge_target).  %% 目标库
-define(merge_src_list, merge_src_list).  %% 源库

%% 合并表信息
-record(merge_table, {
        name = <<>>         %% 表名描述
        ,table = <<>>       %% 表名
        ,dao                %% dao模块
        ,server             %% 服务器信息
        ,next_key = 0       %% 需要修改key的下个值
        ,process = merge_main_proc %% 进程名称
        ,state              %% 状态值
        ,new_srv_id         %% 新SrvId，纠正一些服的SrvId时使用
        ,old_srv_id         %% 旧SrvId，纠正一些服的SrvId时使用
        ,columns = undefined %% 指定合并字段
        ,delete_expire = undefined %% 需要删除过滤数据
    }
).

%% 服务器信息
-record(merge_server, {
        platform = ""       %% 服务器标志
        ,zone_id = 1        %% 区号
        ,data_source        %% 数据源
        ,schema             %% schema
        ,target_schema      %% 目标库schema
        ,realm = 0          %% 阵营值
        ,index = 0          %% 索引
        ,size = 0           %% 服务器大小
    }
).


%% 角色名称
-record(merge_role_name, {
        key = ""             %% 键值
        ,role_id = {0, <<>>} %% 角色ID
        ,name = <<>>         %% 角色名
        ,lev = 0             %% 等级
        ,exp = 0             %% 经验
        ,power = 0           %% 战力
        ,data_source
    }
).

