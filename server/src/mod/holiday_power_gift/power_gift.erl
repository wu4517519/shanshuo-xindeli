%%%-------------------------------------------------------------------
%%% @author liwl <assistabc@qq.com>
%%% @copyright (C) 2018, liwl
%%% @doc
%%% 战力礼包
%%% @end
%%% Created : 30 May 2018 by liwl <assistabc@qq.com>
%%%-------------------------------------------------------------------
-module(power_gift).

%% API
-export([
         init/0
         ,fire/2
         ,gain/2
         ,gifts_info/1
         ,get_label_status/1
        ]).

%% Headers
-include("common.hrl").
-include("role.hrl").
-include("power_gift.hrl").
-include("gain.hrl").
-include("log.hrl").

%%%===================================================================
%%% GM命令
%%%===================================================================
-export([gm_reset/1]).

%% @doc 重置战力礼包
-spec gm_reset(#role{}) -> {ok, #role{}}.
gm_reset(Role) ->
    {ok, Role#role{m_power_gift = init()}}.

%%%===================================================================
%%% API
%%%===================================================================

%% @doc 初始化
-spec init() -> #m_power_gift{}.
init() -> #m_power_gift{}.

%% @doc 获取状态
-spec get_label_status(#role{}) -> Status :: ?power_gift_label_none | ?power_gift_label_point | ?power_gift_label_show.
get_label_status(#role{platform = <<"verifyios">>}) ->
    ?power_gift_label_none;
get_label_status(#role{max_power = MaxPower, m_power_gift = #m_power_gift{gifts = Gifts}}) ->
    PowerList = power_gift_data:power_list(),
    case is_reward(PowerList, MaxPower, Gifts) of
        true -> ?power_gift_label_point;
        _ ->                                    % 没有可领取的奖励
            case power_gift_data:max_power() > MaxPower of
                true ->                         % 还在战力范围内
                    ?power_gift_label_show;
                false ->                        % 不显示标签
                    ?power_gift_label_none
            end
    end.

%% @doc 战力变化
-spec fire(#role{}, integer()) -> ok.
fire(Role = #role{max_power = MaxPower}, OldMaxPower) ->
    case MaxPower > OldMaxPower of
        true -> push_label_status(Role);
        false -> ok
    end,
    ok.

%% @doc 礼包信息
-spec gifts_info(#role{}) -> {ok, list()}.
gifts_info(#role{m_power_gift = #m_power_gift{gifts = Gifts}}) ->
    {ok, Gifts}.

%% @doc 领取礼包
-spec gain(#role{}, Id :: integer()) -> {ok, #role{}} | {false, binary()}.
gain(Role = #role{max_power = Power, m_power_gift = #m_power_gift{gifts = Gifts}}, Id) ->
    case power_gift_data:get(Id) of
        Data = #{reward := [_ | _], power := PowerLimit} when Power >= PowerLimit ->
            case lists:keyfind(Id, #power_gift.id, Gifts) of
                false ->
                    do_gain(Role, Data);
                _ ->
                    {false, ?T("已领取过该战力奖励")}
            end;
        #{power := _} ->
            {false, ?T("未达到战力范围，无法领取奖励")};
        Data when is_map(Data) ->
            ?ERR("[~ts]没有配置对应战力礼包奖励:~w", [Role#role.name, Id]),
            {false, ?T("奖励正在配置中，请稍后再进行领取")};
        _ ->
            {false, ?T("对应战力的奖励还未开放")}
    end.

do_gain(Role, #{id := Id, reward := Reward}) ->
    Gains = format:val_to_gain(Reward, make_power_gift),
    case role_gain:do_notice(Role, Gains) of
        {ok, GainRole = #role{m_power_gift = MPowerGift = #m_power_gift{gifts = Gifts}}} ->
            NewPowerGift = #power_gift{id = Id, status = ?power_gift_stauts_gain},
            NewGifts = lists:keystore(Id, #power_gift.id, Gifts, NewPowerGift),
            NewMPowerGift = MPowerGift#m_power_gift{gifts = NewGifts},
            NewRole = GainRole#role{m_power_gift = NewMPowerGift},
            push_label_status(NewRole),
            log:log_gain(Gains, Role, NewRole, ?log_power_gift, util:fbin("领取战力礼包[Power:~w]", [Id])),
            {ok, NewRole};
        {false, #gain{msg = Msg}} ->
            {false, Msg};
        _ ->
            {false, ?T("背包已满，无法获取")}
    end.

%%%===================================================================
%%% Internal functions
%%%===================================================================

%% @doc 推送等级好礼状态
push_label_status(Role) ->
    IcoStatus = get_label_status(Role),
    push_label_status(Role, IcoStatus),
    ok.

push_label_status(Role = #role{is_ready = ?true}, Status) ->
    role:pack_send(Role, 23402, {Status}),
    ok;
push_label_status(_Role, _Status) -> ok.

%% @doc 释放有奖励可领取
is_reward([], _Power, _Gifts) -> false;
is_reward([{Id, PowerCfg} | Rest], Power, Gifts) when Power >= PowerCfg ->
    case lists:keyfind(Id, #power_gift.id, Gifts) of
        false -> true;
        _ -> is_reward(Rest, Power, Gifts)
    end;
is_reward([_PowerCfg | Rest], Power, Gifts) ->
    is_reward(Rest, Power, Gifts).
