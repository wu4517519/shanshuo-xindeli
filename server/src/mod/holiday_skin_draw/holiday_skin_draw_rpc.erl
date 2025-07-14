%%----------------------------------------------------
%%  不放回皮肤抽奖
%%
%% @author xxxx@xxx.xxx
%%----------------------------------------------------
-module(holiday_skin_draw_rpc).
-export([handle/3]).

-include("common.hrl").
-include("role.hrl").
-include("holiday.hrl").

%%抽奖
handle(26600, {}, Role) ->
    role:send_buff_begin(),
    case holiday_skin_draw:lottery(Role) of
        {ok, NewRole, Sort, Time} ->
            role:send_buff_flush(),
            {reply, {?true, <<>>, Time, Sort}, NewRole};
        {false, Reason} ->
            NewTime =
                case holiday_lib:get_holiday_value(Role, ?hd_993036_func_skin_draw) of
                    {Time, _} ->
                        Time;
                    _ ->
                        0
                end,
            role:send_buff_clean(),
            {reply, {?false, Reason, NewTime, 0}};
        _ ->
            role:send_buff_clean(),
            {reply, {?false, ?T("抽奖失败"), 0, 0}}
    end;

%%获得当前次数
handle(26601, {}, Role) ->
    Data = holiday_skin_draw:get_information(Role),
    {reply, Data};

%%物品播报
handle(26602, {}, _Role) ->
    NewRewardList =
    case erase(skin_draw) of
        RewardList when is_list(RewardList) ->
            RewardList;
        _ ->
            []
    end,
    {reply, {NewRewardList}};

%% 容错匹配
handle(_Cmd, _Data, _Role) ->
    ?DEBUG("模块[~w]收到无效的RPC调用[~w]: ~w", [?MODULE, _Cmd, _Data]),
    {error, unknow_command}.
