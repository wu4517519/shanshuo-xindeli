%%----------------------------------------------------
%% 订阅特权
%%
%% @author linguohui
%%----------------------------------------------------
-module(subscriber).
-export([
    fire/2
    ,zero_flush/1
    ,push/2
    ,init/0
    ,gm_buy/2
    ,gm_reset/1
    ,delete_point/1
]).
-include("common.hrl").
-include("role.hrl").
-include("subscriber.hrl").

%%gm购买
gm_buy(Role, PackageId) ->
    Opt = #{sn => "test", package_id => PackageId, money => 1.0, currency_type => 1},
    fire(Role, Opt).

%%gm过期
gm_reset(Role) ->
    {ok, Role#role{m_subscriber = #m_subscriber{id = 0, buy_unixtime = 0, reward_days = 0}}}.

%% @doc 初始化
init() ->
    #m_subscriber{}.

%% @doc 0点发送特权福利
-spec zero_flush(#role{}) -> {ok, #role{}}.
zero_flush(Role = #role{m_subscriber = #m_subscriber{id = 0}}) ->
    {ok, Role};
zero_flush(Role = #role{m_subscriber = MSubscriber = #m_subscriber{id = Id, buy_unixtime = BuyUnixTime, reward_days = RewardDays}}) ->
    Now = date:unixtime(),
    %%当前需要发奖励的天数
    NowRewardDays = date:day_diff(BuyUnixTime, Now) + 1,
    case NowRewardDays > RewardDays of
        %%需要发奖励
        true ->
            case subscriber_data:get_days(Id) of
                %%过期
                AllDays when is_integer(AllDays), NowRewardDays > AllDays ->
                    case AllDays - RewardDays of
                        %%还有剩余的没发
                        LastDays when LastDays > 0 ->
                            Role1 = reward_subscriber(Role, RewardDays + 1, AllDays),
                            NewMSubscriber = MSubscriber#m_subscriber{id = 0, buy_unixtime = 0, reward_days = 0, is_point = ?true},
                            NewRole = Role1#role{m_subscriber = NewMSubscriber},
                            push(NewRole, 10989),
                            push(NewRole, 10987),
                            {ok, NewRole};
                        %%没有剩余的没发 直接过期
                        _ ->
                            NewMSubscriber = MSubscriber#m_subscriber{id = 0, buy_unixtime = 0, reward_days = 0, is_point = ?true},
                            NewRole = Role#role{m_subscriber = NewMSubscriber},
                            push(NewRole, 10989),
                            push(NewRole, 10987),
                            {ok, NewRole}
                    end;
                %%没过期
                AllDays when is_integer(AllDays) ->
                    Role1 = reward_subscriber(Role, RewardDays + 1, NowRewardDays),
                    NewMSubscriber = MSubscriber#m_subscriber{reward_days = NowRewardDays},
                    NewRole = Role1#role{m_subscriber = NewMSubscriber},
                    push(NewRole, 10989),
                    {ok, NewRole};
                _ ->
                    ?ERR("~ts每日领取订阅特权失败，类型id:~w", [Role#role.name, Id]),
                    {ok, Role}
            end;
        %%不需要发奖励
        _ ->
            case subscriber_data:get_days(Id) of
                %%过期 正常不会走到这里
                AllDays when is_integer(AllDays), NowRewardDays > AllDays ->
                    NewMSubscriber = MSubscriber#m_subscriber{id = 0, buy_unixtime = 0, reward_days = 0, is_point = ?true},
                    NewRole = Role#role{m_subscriber = NewMSubscriber},
                    push(NewRole, 10989),
                    push(NewRole, 10987),
                    ?ERR("~ts每日领取订阅特权玩家数据异常过期，类型id:~w 当前奖励天数~w 过期天数~w", [Role#role.name, Id, NowRewardDays, AllDays]),
                    {ok, NewRole};
                _ ->
                    {ok, Role}
            end
    end.


%% @doc 购买订购特权
-spec fire(#role{}, map()) -> {ok, #role{}}.
fire(Role = #role{m_subscriber = MSubscriber = #m_subscriber{id = OldId}},
    Opt = #{sn := Sn, package_id := PackageId, money := Money}) ->
    case subscriber_data:get_id_reward(PackageId) of
        {TypeId, Reward} when is_integer(TypeId) ->
            case OldId =:= 0 of
                true ->

                    Gain = format:val_to_gain(Reward, subscriber),
                    case role_gain:do_notice(Role, Gain) of
                        {false, _Reason} ->
                            ?ERR("~ts领取订阅特权~w失败", [Role#role.name, TypeId]),
                            {ok, Role};
                        {ok, Role1} ->
                            Role2 = Role1#role{m_subscriber = MSubscriber#m_subscriber{id = TypeId, buy_unixtime = date:unixtime(), reward_days = 1}},
                            NewRole = reward_subscriber(Role2, 1, 1),
                            log:log_gain(Gain, Role, NewRole, ?LS("运营活动_订阅特权"), util:fbin(?LS("订阅特权id:~w"), [TypeId])),
                            push(NewRole, 10989),
                            {ok, NewRole}
                    end;
                _ ->
                    {ok, NRole, _} = charge_lib:to_gold(Role, Opt),
                    log:log_assets(gold, Role, NRole, ?LS("运营活动_订阅特权"), util:fbin(?LS("订阅特权充值:money=~w,sn=~ts package_id=~w"), [Money, Sn, PackageId])),
                    {ok, NRole}
            end;
        _ ->
            {ok, Role}
    end.

%% @doc 推送协议
push(#role{m_subscriber = #m_subscriber{is_point = IsFlag}}, Code = 10987) ->
    sys_conn:pack_send(Code, {IsFlag}),
    ok;
push(#role{m_subscriber = #m_subscriber{id = Id, buy_unixtime = BuyUnixTime}}, Code = 10989) ->
    sys_conn:pack_send(Code, {Id, BuyUnixTime}),
    ok;
push(_, Code) ->
    ?ERR("协议发送错误~w",[Code]),
    ok.

%% @doc 取消红点
-spec delete_point(#role{}) -> #role{}.
delete_point(Role = #role{m_subscriber = Subscriber}) ->
    NewSubscriber = Subscriber#m_subscriber{is_point = ?false},
    NewRole = Role#role{m_subscriber = NewSubscriber},
    push(NewRole, 10987),
    NewRole.

%%%===================================================================
%%% Internal functions
%%%===================================================================
%%奖励发邮件
reward_subscriber(Role, NowDays, TargetDay) when NowDays > TargetDay ->
    Role;
reward_subscriber(Role = #role{m_subscriber = #m_subscriber{id = Id}}, NowDays, TargetDay) ->
    AllReward =
    case subscriber_data:get_day_reward(Id) of
        {DayReward, SevenDayReward} when is_list(DayReward), is_list(SevenDayReward) ->
            case NowDays =:= 1 orelse (max(1, NowDays - 1) rem 7) =:= 0  of
                %%1 8 15 22 29天加多额外奖励
                true ->
                    DayReward ++ SevenDayReward;
                _ ->
                    DayReward
            end;
        _ ->
            ?ERR("~ts每日领取订阅特权失败，类型id:~w", [Role#role.name, Id]),
            []
    end,
    {Assets, Items} = format:split_assets_items(AllReward),
    Title = ?T("专属特权奖励邮件"),
    Content = ?T("亲爱的冒险者大人，专属于您的好礼，快马加鞭为您送上，以下是您激活的专属特权奖励内容，请查收"),
    Remark = util:fbin(?LS("订阅特权id:~w第~w天奖励"), [Id, NowDays]),
    {ok, NewRole} = mail:add(Role, {Title, Content, Assets, Items, Remark, ?week_s + date:unixtime()}),
    reward_subscriber(NewRole, NowDays + 1, TargetDay).