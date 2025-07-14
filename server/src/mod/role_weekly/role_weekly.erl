%%----------------------------------------------------
%% 玩家周报数据处理
%% 部分角色数据在玩家进程处理，下线时同步到dets中
%%
%% @author wujinhan<947537249@qq.com>
%%----------------------------------------------------
-module(role_weekly).
-export([
    login/1
    ,logout/1
    ,init/0
    ,zero_flush/1
    ,combat_over_fire/2
    ,fire/2
    ,apply_timer/1
]).
-include("common.hrl").
-include("role.hrl").
-include("weekly.hrl").
-include("login.hrl").
-include("var.hrl").
-include("combat.hrl").
-include("item.hrl").
-include("partner.hrl").
-include("timer.hrl").
-include("dungeon.hrl").
-include("rank.hrl").

%% @doc 初始化
init() ->
    #m_weekly{}.

%% @doc 登录处理
-spec login(#role{}) -> {ok, #role{}}.
login(Role = #role{id = RoleId}) ->
    Flag = var:get_var(Role, day, ?var_day_is_first_online, 0),
    case Flag =:= ?false of
        true ->
            catch role_weekly_mgr:info({add_login_day, RoleId});
        _ ->
            skip
    end,
    NewRole = var:set_var(Role, day, ?var_day_is_first_online, 1),
    {ok, NewRole1} = apply_timer(NewRole),
    {ok, NewRole1}.

apply_timer(Role = #role{id = RoleId, account = Account, name = Name, lev = Lev, face_id = FaceId, power = Power, partner_bag = #partner_bag{partner_list = PartnerList}, channel = Channel}) ->
    StarTowerRank = role_weekly_mgr:get_rank(RoleId, ?rank_star_tower),
    EndLessRank = role_weekly_mgr:get_rank(RoleId, ?rank_endless_round),
    RateRank = role_weekly_mgr:get_rank(RoleId, ?rank_dungeon),
    PartnerInfos = [{Id, Bid, Star, PLev, BreakLev, CampType, UseSkin} || #partner{id = Id, bid = Bid, star = Star, lev = PLev, break_lev = BreakLev, camp_type = CampType, use_skin = UseSkin} <- PartnerList, Star >= 5],
    catch role_weekly_mgr:info({time_sync_role_data, RoleId, Account, Name, Lev, FaceId, Power, RateRank, Channel, StarTowerRank, EndLessRank, PartnerInfos}),     %% 定时同步部分数据
    Timer1 = #timer{id = weekly_sync_role_data, timeout = 600 * 1000, times = 1, m = ?MODULE, f = apply_timer, a = []},
    NewRole = role_timer:set(Timer1, Role),
    {ok, NewRole}.

%% @doc 0点更新
-spec zero_flush(#role{}) -> {ok, #role{}}.
zero_flush(Role = #role{id = RoleId, login = #login{login_time = LoginTime}}) ->
    Now = date:unixtime(),
    ZeroTime = date:unixtime(zero) - ?day_s,
    catch role_weekly_mgr:info({add_acc_time, RoleId, Now - max(ZeroTime, LoginTime)}),     %% 累计当天的在线时长
    Flag = var:get_var(Role, day, ?var_day_is_first_online, 0),
    case Flag =:= ?false of
        true ->
            catch role_weekly_mgr:info({add_login_day, RoleId});        %% 增加在线天数
        _ ->
            skip
    end,
    NewRole = var:set_var(Role, day, ?var_day_is_first_online, 1),
    {ok, NewRole}.

%% @doc 登出处理
-spec logout(#role{}) -> {ok, #role{}}.
logout(Role = #role{id = RoleId, account = Account, name = Name, lev = Lev, face_id = FaceId, power = Power,
        partner_bag = #partner_bag{partner_list = PartnerList}, channel = Channel, login = #login{login_time = LoginTime}, m_weekly = #m_weekly{used_partners = Partners,
        get_partner = GetPartner, get_gold = GetGold, get_high_recruit = GetRecruit, get_crystal = GetCrystal, get_sprite = SpriteList, send_point = SendPoint}}) ->
    StarTowerRank = role_weekly_mgr:get_rank(RoleId, ?rank_star_tower),
    EndLessRank = role_weekly_mgr:get_rank(RoleId, ?rank_endless_round),
    RateRank = role_weekly_mgr:get_rank(RoleId, ?rank_dungeon),
    PartnerInfos = [{Id, Bid, Star, PLev, BreakLev, CampType, UseSkin} || #partner{id = Id, bid = Bid, star = Star, lev = PLev, break_lev = BreakLev, camp_type = CampType, use_skin = UseSkin} <- PartnerList, Star >= 5],
    Now = date:unixtime(),
    ZeroTime = date:unixtime(zero),
    catch role_weekly_mgr:info({add_acc_time, RoleId, Now - max(ZeroTime, LoginTime)}),     %% 累计当天的在线时长
    catch role_weekly_mgr:info({sync_role_data, RoleId, Partners, GetPartner, GetGold, GetRecruit, GetCrystal, SpriteList, SendPoint}),
    catch role_weekly_mgr:info({time_sync_role_data, RoleId, Account, Name, Lev, FaceId, Power, RateRank, Channel, StarTowerRank, EndLessRank, PartnerInfos}),     %% 定时同步部分数据
    NewRole = Role#role{m_weekly = #m_weekly{used_partners = [], get_partner = [], get_gold = 0, get_high_recruit = 0, get_crystal = 0, get_sprite = [], send_point = 0}},
    {ok, NewRole}.

%% @doc 数据统计
-spec fire(#role{}, tuple()) -> {ok, #role{}}.
fire(Role = #role{m_weekly = MWeekly = #m_weekly{get_partner = OldGetPartner}}, {add_partner, Bids}) -> %% 获得五星英雄情况
    NewRole = Role#role{m_weekly = MWeekly#m_weekly{get_partner = OldGetPartner ++ Bids}},
    NewRole;
fire(Role = #role{m_weekly = MWeekly = #m_weekly{get_gold = OldGetGold}}, {add_gold, Val}) -> %% 获得钻石
    NewRole = Role#role{m_weekly = MWeekly#m_weekly{get_gold = OldGetGold + Val}},
    NewRole;
fire(Role = #role{m_weekly = MWeekly = #m_weekly{get_high_recruit = OldGetHighRecruit, get_crystal = OldGetCrystal, get_sprite = SpriteList}}, {add_recruit_or_crystal, List}) -> %% 获得水晶或高级召唤券或精灵
    Fun1 = fun({BaseId, _, Num}, {Acc1, Acc2, Acc3}) ->
        case item_data:get(BaseId) of
            #item_base{type = Type} ->
                if
                    BaseId =:= 14001 ->
                        {Acc1 + Num, Acc2, Acc3};
                    BaseId =:= 10403 ->
                        {Acc1, Acc2 + Num, Acc3};
                    Type =:= ?item_type_sprite ->
                        {Acc1, Acc2, add_sprite(BaseId, Acc3, Num)};
                    true ->
                        {Acc1, Acc2, Acc3}
                end;
            _ ->
                {Acc1, Acc2, Acc3}
        end
    end,
    Fun2 = fun(#item{type = Type, base_id = BaseId}, {Acc1, Acc2, Acc3}) ->
        if
            BaseId =:= 14001 ->
                {Acc1 + 1, Acc2, Acc3};
            BaseId =:= 10403 ->
                {Acc1, Acc2 + 1, Acc3};
            Type =:= ?item_type_sprite ->
                {Acc1, Acc2, [BaseId | Acc3]};
            true ->
                {Acc1, Acc2, Acc3}
        end
    end,
    {Num1, Num2, NewSpriteList} = case List of
                       [{_, _, _} | _] ->
                           lists:foldl(Fun1, {0, 0, SpriteList}, List);
                       [#item{} | _] ->
                           lists:foldl(Fun2, {0, 0, SpriteList}, List);
                       _ ->
                           {0, 0, 0}
                   end,
    NewRole = Role#role{m_weekly = MWeekly#m_weekly{get_high_recruit = OldGetHighRecruit + Num2, get_crystal = OldGetCrystal + Num1, get_sprite = NewSpriteList}},
    NewRole;
fire(Role = #role{m_weekly = MWeekly = #m_weekly{send_point = OldSendPoint}}, {add_send_point, Time}) -> %% 赠送友情点
    NewRole = Role#role{m_weekly = MWeekly#m_weekly{send_point = OldSendPoint + Time}},
    NewRole;
fire(Role, _) ->
    Role.

add_sprite(_BaseId, SpriteList, 0) ->
    SpriteList;
add_sprite(BaseId, SpriteList, N) ->
    NewSpriteList = [BaseId | SpriteList],
    add_sprite(BaseId, NewSpriteList, N - 1).

%% @doc 战斗结算后回调, 统计使用的英雄情况(发起战斗方)
-spec combat_over_fire(#role{}, #combat_result{}) -> #role{}.
combat_over_fire(Role = #role{m_weekly = MWeekly = #m_weekly{used_partners = Partners}}, #combat_result{a_stat_info = AStatInfo}) ->
    PartnerList = [Bid || #{object_bid := Bid} <- AStatInfo],
    NewPartners = cal_used_partners(Role, Partners, PartnerList),
    NewRole = Role#role{m_weekly = MWeekly#m_weekly{used_partners = NewPartners}},
    NewRole.

cal_used_partners(_Role, Partners, []) ->
    Partners;
cal_used_partners(Role, Partners, [Bid | T]) ->
    Time = list_util:keyfind(Bid, Partners, 0),
    NewPartners = lists:keystore(Bid, 1, Partners, {Bid, Time + 1}),
    cal_used_partners(Role, NewPartners, T).

