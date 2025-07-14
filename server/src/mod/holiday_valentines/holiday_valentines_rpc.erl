%%----------------------------------------------------
%% 情人节大作战
%%
%% @author wujinhan<947537249@qq.com>
%%----------------------------------------------------
-module(holiday_valentines_rpc).
-export([handle/3]).

-include("common.hrl").
-include("role.hrl").

%%查询活动信息
handle(28500, {}, Role) ->
    holiday_valentines:push_base_info(Role),
    ok;

%% 领取奖励
handle(28501, {IdList}, Role) ->
    role:send_buff_begin(),
    UsortIdList = lists:usort(IdList),
    case holiday_valentines:get_reward(UsortIdList, Role) of
        {ok, NewRole} ->
            role:send_buff_flush(),
            {reply, {?true, <<>>}, NewRole};
        {false, Reason} ->
            role:send_buff_clean(),
            {reply, {?false, Reason}};
        _ ->
            role:send_buff_clean(),
            {reply, {?false, ?T("领取奖励失败")}}
    end;

%% 捐献物品
handle(28502, {Id, 0}, _Role) ->
    {reply, {?false, ?T("数量不能为0"), Id}};
handle(28502, {Id, Num}, Role) ->
    case holiday_valentines:donate(Role, Id, Num) of
        {ok, NewRole} ->
            {reply, {?true, <<>>, Id}, NewRole};
        {false, Msg} ->
            {reply, {?false, Msg, Id}}
    end;

%% 容错匹配
handle(_Cmd, _Data, _Role) ->
    ?DEBUG("模块[~w]收到无效的RPC调用[~w]: ~w", [?MODULE, _Cmd, _Data]),
    {error, unknow_command}.
