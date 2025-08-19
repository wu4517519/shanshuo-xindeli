%%----------------------------------------------------
%% 角色查询索引
%% @author whjing2011@gmail.com
%%----------------------------------------------------

%% 角色ID索引
-record(id_index, {
        id = {0, <<>>}        %% 角色ID
        ,name = <<>>            %% 角色名
        ,acc = <<>>            %% 角色账号
        ,pid                   %% 角色PID
        ,conn_pid              %% 连接PID
        ,login_err = 0
    }).

%% 角色名索引
-record(name_index, {
        name = <<>>            %% 角色名
        ,id = {0, <<>>}        %% 角色ID
        ,acc = <<>>            %% 角色账号
        ,pid                   %% 角色PID
        ,conn_pid              %% 连接PID
    }
).
