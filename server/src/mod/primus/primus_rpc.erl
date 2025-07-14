%%----------------------------------------------------
%%  最强仙尊——神殿玩法-rpc
%%
%% @author whjing2011@gmail.com
%%----------------------------------------------------
-module(primus_rpc).
-export([handle/3]).

-include("common.hrl").
-include("role.hrl").
-include("var.hrl").

%% 基本信息
handle(20700, {}, Role) ->
    primus:push_base(Role),
    ok;

%% 列表信息
handle(20701, {}, Role) ->
    primus:push_list(Role),
    ok;

%% 挑战
handle(20702, {Pos, Num}, Role) ->
    case primus:combat(Role, Pos, Num) of 
        {false, Reason} ->
            {reply, {?false, Reason}};
        {ok, NRole} ->
            {reply, {?true, <<>>}, NRole}
    end;

%% 挑战日志
handle(20703, {Pos}, _Role) ->
    {reply, {Pos, primus_mgr:get_logs(Pos)}};

%% 星河红点
handle(20706, {}, Role) ->
    primus:push_red_point(Role),
    NRole = var:set_list_val(Role, day, ?var_day_first_login_red_point, primus, 0),
    {ok, NRole};

%% 容错匹配
handle(_Cmd, _Data, _Role) ->
    ?DEBUG("模块[~w]收到无效的RPC调用[~w]: ~w", [?MODULE, _Cmd, _Data]),
    {error, unknow_command}.
