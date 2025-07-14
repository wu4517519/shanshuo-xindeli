%%----------------------------------------------------
%% 勇者夺宝
%%
%% @author liufenglin 240039421@qq.com
%%----------------------------------------------------
-module(holiday_snatch_rpc).
-export([handle/3]).

-include("common.hrl").
-include("role.hrl").

%% 请求面板信息
handle(25700, {}, Role) ->
    holiday_snatch_lib:info(Role),
    ok;

%% 夺宝购买
handle(25701, {_Pos, Num}, _Role) when Num =< 0 ->
    {reply, {?false, ?T("购买数量异常")}};
handle(25701, {Pos, Num}, Role) ->
    role:send_buff_begin(),
    case holiday_snatch_lib:buy(Role, Pos, Num) of
        {ok, NewRole} ->
            role:send_buff_flush(),
            {reply, {?true, ?T("购买成功")}, NewRole};
        {false, Msg} ->
            role:send_buff_clean(),
            {reply, {?false, Msg}}
    end;

%% 当前夺宝开奖信息
handle(25702, {Pos}, Role) ->
    holiday_snatch_lib:get_win_info_pos(Role, Pos),
    ok;

%% 请求全部中奖日志
handle(25703, {}, _Role) ->
    holiday_snatch_lib:get_all_log(),
    ok;

%% 请求个人记录日志
handle(25704, {}, Role) ->
    holiday_snatch_lib:get_role_log(Role),
    ok;


%% 容错匹配
handle(_Cmd, _Data, _Role) ->
    ?DEBUG("模块[~w]收到无效的RPC调用[~w]: ~w", [?MODULE, _Cmd, _Data]),
    {error, unknow_command}.
