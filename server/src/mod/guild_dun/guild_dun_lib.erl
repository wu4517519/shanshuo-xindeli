%%----------------------------------------------------
% 公会副本相关操作
%% @author liufenglin
%%----------------------------------------------------
-module(guild_dun_lib).
-export([
         init/0
        ,init/1
        ,get_info/1
        ,get_dun_info/2
        ,get_formation/2
        ,get_rank/1
        ,combat_start/5
        ,combat_over/4
        ,get_box_info/1
        ,get_box_award/2
        ,login/1
        ,ready/1
        ,buy_count/1
        ,buy_count_info/1
        ,auto_info/2
        ,auto_combat/2
        ,guild_dun_rank_guild/1
        ,guild_dun_rank_role/4
        ,push/1
        ,ref_buff/1
        ,add_buff/1
        ,five_flush/1
        ,get_award_info/1
        ,get_award/2
        ,push_is_double/1
        ,assemble/1
        ,reset_first/1
        ,clean_dps/1
]).
-export([
        gm_kill/2
        ,gm_pass/3
]).
-include("common.hrl").
-include("role.hrl").
-include("partner.hrl").
-include("guild.hrl").
-include("combat.hrl").
-include("gain.hrl").
-include("log.hrl").
-include("activity.hrl").
-include("var.hrl").
-include("guild_dun.hrl").
-include("game_assets.hrl").
-include("vip.hrl").
-include("trigger.hrl").
-include("avatar.hrl").
-include("formation.hrl").
-include("unit.hrl").
-include("assets.hrl").
-include("looks.hrl").

%% gm击杀boss
-spec gm_kill(#role{}, pos_integer()) -> #role{}.
gm_kill(Role = #role{guild_bag = #guild_bag{id = Gid, name = GName}, m_guild_dun = GuildDun = #m_guild_dun{dps_list = DpsLists}}, BossId) ->
    OldBossDps = list_util:keyfind(BossId, DpsLists, 0),
    NewBossDpsLists = lists:keystore(BossId, 1, DpsLists, {BossId, OldBossDps + 100000}),
    Role2 = Role#role{m_guild_dun = GuildDun#m_guild_dun{dps_list = NewBossDpsLists}},
    GuildBoosRankInfo = to_guild_dun_rank_role(Role2, BossId),
%%    guild_dun_rank:info({update, GuildBoosRankInfo, Gid}),
    guild_dun:add_dps(Gid, 1000000, BossId, [], ?COMBAT_RESULT_WIN, GName, GuildBoosRankInfo),
    Role2.

%% gm通关到指定关卡
gm_pass(Role, Id, MaxId) when Id >= MaxId ->
    Role;
gm_pass(Role, Id, MaxId) ->
    case guild_dun_data:get_boss_ids(Id) of
        [{BossId, _}] ->
            NRole = gm_kill(Role, BossId),
            gm_pass(NRole, Id + 1, MaxId);
        _ ->
            Role
    end.

%% @doc 数据初始化
init() -> #m_guild_dun{}.

%% @doc 登录判断次数
login(Role) ->
    NRole = reset_first(Role),
    push_is_double(Role),

    {ok, NRole}.

ready(Role) ->
    push_is_double(Role),
    ok.

%% @doc 玩家5点更新处理
-spec five_flush(#role{}) -> {ok, #role{}}.
five_flush(Role) ->
    {ok, Role}.
%%five_flush(Role = #role{m_guild_dun = GuildDun}) ->
%%    Week = date:day_of_the_week(),
%%    case Week == 1 of
%%        true ->
%%            {ok, Role#role{m_guild_dun = GuildDun#m_guild_dun{dps_list = []}}};
%%        _ ->
%%            {ok, Role}
%%    end.

%% @doc 加公会副本buff
-spec add_buff(#role{}) -> {ok, #role{}, binary()} | {false, binary()}.
add_buff(#role{guild_bag = #guild_bag{id = {0, <<>>}}}) ->
    {false, ?T("加入公会后才能使用")};
add_buff(Role = #role{id = RoleId, name = Name, guild_bag = #guild_bag{pid = GPid}}) ->
    BuffCost = guild_dun_data:const(buff_cost),
    BuffItem = guild_dun_data:const(buff_item),
    Loss1 = format:val_to_loss([{BuffItem, 1}], add_buff),
    case role_gain:do(Role, Loss1) of
        {ok, NRole} ->
            case guild_dun:add_buff(NRole) of
                {false, Msg} -> {false, Msg};
                {ok, Msg} ->
                    log:log_gain(Loss1, Role, NRole, ?log_guild_dun, ?T("加公会副本buff1")),
                    Msg2 = util:fbin(?T("为公会全员增加攻击buff效果。"), []),
                    guild_handle:add_guild_log(RoleId, Name, GPid, Msg2, ?guild_oth_log),
                    {ok, NRole, Msg}
            end;
        _ ->
            Loss2 = format:val_to_loss([{?assets_gold, BuffCost}], add_buff),
            case role_gain:do(Role, Loss2) of
                {ok, NRole} ->
                    case guild_dun:add_buff(NRole) of
                        {false, Msg} -> {false, Msg};
                        {ok, Msg} ->
                            log:log_gain(Loss1, Role, NRole, ?log_guild_dun, ?T("加公会副本buff2")),
                            Msg3 = util:fbin(?T("为公会全员增加攻击buff效果。"), []),
                            guild_handle:add_guild_log(RoleId, Name, GPid, Msg3, ?guild_oth_log),
                            {ok, NRole, Msg}
                    end;
                {false, #loss{msg = Msg}} ->
                    {false, Msg}
            end
    end.

%% @doc 刷新公会副本buff 推送公会成员
-spec ref_buff(#role{}) -> {ok, #role{}}.
ref_buff(Role) ->
    get_info(Role),
    {ok, Role}.

%% @doc 获取阵法信息
-spec get_formation(#role{}, pos_integer()) -> tuple().
get_formation(#role{m_guild_dun = #m_guild_dun{formation_list = PList}}, SysType) ->
    #formation_sys{type = FormationType, pos_info = PosInfo} =
    case lists:keyfind(SysType, #formation_sys.id, PList) of
        false -> #formation_sys{};
        F -> F
    end,
    {FormationType, PosInfo}.

%% @doc 初始化公会副本
init(Gid) ->
    FId = 1,
    BossList = guild_dun_data:get_boss_ids(FId),
    UnitHp = init_unit_hp(BossList, []),
    #guild_dun{id = Gid, f_id = FId, boss_list = BossList, unit_hp = UnitHp}.
init_unit_hp([], L) ->
    L;
init_unit_hp([{BossId, _}|BossList], L) ->
    UnitHp = case guild_dun_data:get_unit_id(BossId) of
        undefine ->
            [];
        UnitId ->
            case unit_monster:gen_fight_objects(20,UnitId) of
                [] ->
                    [];
                [DefendList | _] ->
                    [{MonBid, HpMax}||#fight_object{object_bid = MonBid, hp_max = HpMax}<-DefendList]
            end
    end,
    init_unit_hp(BossList, [{BossId, UnitHp}|L]).

%% 获取当前联盟挑战中的id
get_f_id(#role{guild_bag = #guild_bag{id = Gid}}) ->
    get_f_id(Gid);
get_f_id(Gid) ->
    case guild_dun_mgr:get_guild_dun(Gid) of
        #guild_dun{f_id = FId} -> FId;
        _ -> 0
    end.

%% @doc 获取公会副本信息
get_info(Role = #role{guild_bag = #guild_bag{id = Gid}}) ->
    case guild_dun_mgr:get_guild_dun(Gid) of
        #guild_dun{f_id = FId, max_id = MaxId, boss_list = BossListT, buff_lev = BuffLev, buff_end_time = EndTime, assemble_time = AssembleTime} ->
            BossList = ref_boss_hp(BossListT, []),
%%            Count = var:get_var(Role, day, ?var_day_guild_dun_count, guild_dun_data:const(free_time)),
%%            BuyCount = var:get_var(Role, day, ?var_day_guild_dun_buy_count, 0),
            Count = var:get_list_val(Role, day, ?var_day_guild_dun_count_list, FId, guild_dun_data:const(free_time)),
            BuyCount = var:get_list_val(Role, day, ?var_day_guild_dun_buy_count_list, FId, 0),

            DatMaxId = length(lists:usort(guild_dun_data:get_all_fid())),
            CombatList = var:get_var(Role, day, ?var_day_guild_dun_combat, []),
            Fun =
            fun({IdT, _}, Acc) ->
                case lists:keyfind(IdT, 1, CombatList) of
                    {_, Dps0, _, _, _, _} -> [{IdT, Dps0}|Acc];
                    _ -> [{IdT, 0}|Acc]
                end
            end,
            PushList = lists:foldl(Fun, [], BossList),
            RefEndTime = date:week_next_diff([1], {5, 0, 0}),
            {Num, _} = var:get_var(Role, five, ?var_day_five_worship_guild_dun, {0, []}),
            Now = date:unixtime(),
            ?DEBUG("=公会副本数据：~w~n", [{min(FId, DatMaxId), min(MaxId, DatMaxId), Count, BuyCount, BossList, PushList, BuffLev, max(0, EndTime - Now), RefEndTime}]),
            role:pack_send(21300, {min(FId, DatMaxId), min(MaxId, DatMaxId), Count, BuyCount, BossList, PushList, BuffLev, max(0, EndTime - Now), RefEndTime, Num, max(0, AssembleTime - Now)});
        _ ->
            ok
    end.
ref_boss_hp([], L) ->
    L;
ref_boss_hp([{BossId, Hp}|BossList], L) ->
    case guild_dun_data:get_unit_id(BossId) of
        undefine -> ref_boss_hp(BossList, [{BossId, Hp}|L]);
        UnitId ->
            MaxHp = unit_monster:get_boss_hp_max(UnitId),
            ref_boss_hp(BossList, [{BossId, min(Hp, MaxHp)}|L])
    end.

%% @doc 请求公会章节信息
get_dun_info(#role{guild_bag = #guild_bag{id = Gid}}, FId) ->
    case guild_dun_mgr:get_guild_dun(Gid) of
        #guild_dun{f_id = FId, boss_list = BossList} ->
            BossList;
        _ -> []
    end.

%% @doc 请求公会章节信息
get_day_dps(#role{guild_bag = #guild_bag{id = Gid}}) ->
    case guild_dun_mgr:get_guild_dun(Gid) of
        #guild_dun{day_dps = Dps} ->
            Dps;
        _ -> 0
    end.

%% @doc 请求公会副本伤害公会排行榜
guild_dun_rank_guild(Role = #role{guild_bag = #guild_bag{name = MyName, id = Gid}}) ->
    List = guild_dun_rank:get_guild_rank(),
    {MyRank, MyMaxId} = case lists:keyfind(Gid, #guild_dun_rank_guild.gid, List) of
        #guild_dun_rank_guild{rank = MyRank1, max_id = MyMaxId1} ->
            {MyRank1, MyMaxId1};
        _ -> 
            {0, 0}
    end,
    MyDayDps = get_day_dps(Role),
    {OwnerId, OwnerName, FaceId, Lev, Power, AvatarBid} =
        case lists:keyfind(1, #guild_dun_rank_guild.rank, List) of
            #guild_dun_rank_guild{gid = GuildId} ->
                case guild_lib:elem(GuildId, #guild.members) of
                    {ok, List3} ->
                        %% 获取会长信息
                        case lists:keyfind(1, #guild_member.post, List3) of
                            #guild_member{id = OwnerId1, avatar_bid = AvatarBid1,
                                face = FaceId1, power = Power1, lev = Lev1, name = OwnerName1} ->
                                {OwnerId1, OwnerName1, FaceId1, Lev1, Power1, AvatarBid1};
                            _ ->
                                {{0, <<>>}, <<>>, 0, 0, 0, 0}
                        end;
                    _ ->
                        {{0, <<>>}, <<>>, 0, 0, 0, 0}
                end;
            _ -> {{0, <<>>}, <<>>, 0, 0, 0, 0}
        end,
    {MyName, MyRank, MyMaxId, MyDayDps, OwnerId, OwnerName, FaceId, Lev, Power, AvatarBid, List}.

%% @doc 请求公会副本伤害个人排行榜
guild_dun_rank_role(#role{guild_bag = #guild_bag{id = {0, <<>>}}}, _BossId, _StartNum, _EndNum) ->
    {0, 0, []};
guild_dun_rank_role(#role{id = RId, guild_bag = #guild_bag{id = GuildId}, m_guild_dun = #m_guild_dun{dps_list = DpsLists}}, BossId, StartNum, EndNum) ->
    List = guild_dun_rank:get_boss_rank(GuildId, BossId),
    {ok, MembersT} = guild_lib:elem(GuildId, #guild.members),
    Members = [MId || #guild_member{id = MId} <- MembersT],
    List2 = lists:keysort(#guild_dun_rank_role.all_dps, [Data || Data = #guild_dun_rank_role{r_id = RankRid} <- List, lists:member(RankRid, Members)]),
    Fun = fun(GuildDunRank, {Rank, Acc}) ->
        NAcc = [GuildDunRank#guild_dun_rank_role{rank = Rank} | Acc],
        {Rank + 1, NAcc}
    end,
    {_, List3} = lists:foldl(Fun, {1, []}, lists:reverse(List2)),
    PushList = [Data || Data = #guild_dun_rank_role{rank = TarRank} <- List3, TarRank >= StartNum, TarRank =< EndNum],
    MyDps = list_util:keyfind(BossId, DpsLists, 0),
    MyRank = case lists:keyfind(RId, #guild_dun_rank_role.r_id, List3) of
        #guild_dun_rank_role{rank = MyRank1} ->
            MyRank1;
        _ -> 
            0
    end,
    {MyRank, MyDps, PushList}.

%% @doc 请求公会副本排行榜
get_rank(#role{guild_bag = #guild_bag{id = Gid}}) ->
    case guild_dun_mgr:get_guild_dun(Gid) of
        #guild_dun{rank_list = RankList} ->
            RankList2 = [{R, Name, Post, Count, OldDps}||{_RId, R, Name, Post, Count, OldDps}<-RankList],
            RankList2;
        _ -> []
    end.

%% @doc 击杀boss后推送处理
-spec push(#role{}) -> {ok, #role{}}.
push(Role) ->
    BoxList = get_box_info(Role),
    role:pack_send(21303, {BoxList}),
    {ok, Role}.

%% @doc 请求公会副本宝箱
get_box_info(Role = #role{guild_bag = #guild_bag{id = Gid}}) ->
    case guild_dun_mgr:get_guild_dun(Gid) of
        #guild_dun{box_award = BoxList} ->
            GetList = var:get_var(Role, timeout, ?var_time_out_guild_dun_box_award, []),
            Fun =
            fun({FId, Num}, Acc) ->
                GetNum = list_util:keyfind(FId, GetList, 0),
                [{FId, max(0, Num - GetNum)}|Acc]
            end,
            lists:foldl(Fun, [], BoxList);
        _ -> []
    end.

%% @doc 领取公会副本宝箱
get_box_award(Role = #role{guild_bag = #guild_bag{id = Gid}}, FId) ->
    BoxList = get_box_info(Role),
    case list_util:keyfind(FId, BoxList, 0) of
        Num when Num > 0 ->
            AwardList = guild_dun_data:get_box_award(FId),
            {ItemId, ItemNum, _, Flag} = util:rand_list(AwardList, 3),
            GL = format:val_to_gain([{ItemId, ItemNum}], get_box_award),
            case role_gain:do_notice(Role, GL) of
                {ok, NRole} ->
                    log:log_gain(GL, Role, NRole, ?log_guild_dun, util:fbin("领取公会副本宝箱奖励,公会ID:~w,章节ID:~w", [Gid, FId])),
                    TimeEnd = date:unixtime() + date:week_next_diff([1], {5, 0, 0}),
                    GetList = var:get_var(Role, timeout, ?var_time_out_guild_dun_box_award, []),
                    NewGetList =
                    case lists:keyfind(FId, 1, GetList) of
                        {FId, GetNum} -> lists:keystore(FId, 1, GetList, {FId, GetNum + 1});
                        _ -> [{FId, 1}|GetList]
                    end,
                    do_box_award_notice(Role, {ItemId, ItemNum}, Flag),
                    NewRole = var:set_var(NRole, {timeout, TimeEnd}, ?var_time_out_guild_dun_box_award, NewGetList),
                    {ok, NewRole, Num - 1};
                {false, #gain{msg = Msg}} ->
                    {false, Msg};
                _ ->
                    {false, ?T("开启宝箱失败")}
            end;
        _ ->
            {false, ?T("没有宝箱可以领取")}
    end.
do_box_award_notice(_Role, _, ?false) ->
    ok;
do_box_award_notice(#role{id = RoleId, name = Name, guild_bag = #guild_bag{id = Gid}}, {ItemId, ItemNum}, ?true) ->
    Members = case guild_lib:elem(Gid, #guild.members) of
                  {ok, MembersTemp = [_ | _]} ->
                      MembersTemp;
                  _ -> []
              end,
    Msg = util:format_ex(?T("恭喜~s人品大爆发,在公会副本开BOSS宝箱时,幸运的获得~s！"),
        [color:format({name, RoleId, Name}), color:format({item, {ItemId, ItemNum}})]),
    notice:broadcast(guild, Members, sys_guild, Msg).

%% @doc 请求购买挑战次数信息
buy_count_info(Role) ->
%%    BuyCount = var:get_var(Role, day, ?var_day_guild_dun_buy_count, 0),
    FId = get_f_id(Role),
    BuyCount = var:get_list_val(Role, day, ?var_day_guild_dun_buy_count_list, FId, 0),

    MaxBuyCount = lists:max(guild_dun_data:get_buy_count()),
%%    Count = var:get_var(Role, day, ?var_day_guild_dun_count, guild_dun_data:const(free_time)),
    Count = var:get_list_val(Role, day, ?var_day_guild_dun_count_list, FId, guild_dun_data:const(free_time)),
    if
        Count > 0 -> {false, ?T("挑战次数为0时可购买，请努力挑战Boss！")};
        BuyCount>=MaxBuyCount -> {false, ?T("今日购买次数已用完, 无法购买")};
        true -> {ok, BuyCount+1}
    end.

%% @doc 购买挑战次数
buy_count(Role = #role{m_vip = #m_vip{lev = VipLev}}) ->
    case buy_count_info(Role) of
        {false, Msg} ->
            {false, Msg};
        {ok, BuyCount} ->
            MaxCount = guild_dun_data:get_buy_count_by_vip(VipLev),
            case BuyCount>MaxCount of
                true ->
                    {false, ?T("vip等级不足")};
                _ ->
                    Expend = guild_dun_data:get_expend_by_count(BuyCount),
                    GL = format:val_to_loss(Expend, guild_dun_buy_count),
                    case role_gain:do(Role, GL) of
                        {ok, NRole} ->
                            log:log_gain(GL, Role, NRole, ?log_guild_dun, util:fbin("购买公会副本挑战次数:~w", [Expend])),
%%                            NewRole1 = var:set_var(NRole, day, ?var_day_guild_dun_count, 1),
%%                            NewRole2 = var:set_var(NewRole1, day, ?var_day_guild_dun_buy_count, BuyCount),
                            FId = get_f_id(Role),
                            DayDunTime = lists:max(guild_dun_data:get_buy_count()) - BuyCount,
                            guild_member:update(Role, {update_day_dun_time, DayDunTime}),
                            NewRole1 = var:set_list_val(NRole, day, ?var_day_guild_dun_count_list, FId, 1),
                            NewRole2 = var:set_list_val(NewRole1, day, ?var_day_guild_dun_buy_count_list, FId, BuyCount),

                            {ok, NewRole2, 1, BuyCount};
                        {false, #loss{msg = _Msg}} ->
                            {false, ?T("钻石不足")}
                    end
            end
    end.

%% @doc 判断公会等级
check_guild_lev(Gid, BossId) ->
    case guild_lib:info(by_id, Gid) of
        {ok, #guild{lev = GuildLev}} ->
            [LimitLev] = guild_dun_data:get_limit_lv(guild_dun_data:get_f_id(BossId)),
            case LimitLev>GuildLev of
                true -> false;
                _ -> true
            end;
        _ ->
            false
    end.

%% @doc 扫荡信息
auto_info(Role = #role{guild_bag = #guild_bag{id = Gid}}, BossId) ->
    List = var:get_var(Role, day, ?var_day_guild_dun_combat, []),
%%        Count =< 0 -> {false, ?T("没有挑战次数可扫荡")};
    case lists:keyfind(BossId, 1, List) of
        false ->
            {false, ?T("需挑战1次后才可扫荡")};
        {BossId, Dps, MonDpsList, BestPartnerId, TargetName, PartnerDpsList} ->
            case guild_dun_mgr:get_guild_dun(Gid) of
                #guild_dun{boss_list = BossList} ->
                    case lists:keyfind(BossId, 1, BossList) of
                        {BossId, Hp} when Hp>0 ->
                            {ok, Dps, MonDpsList, BestPartnerId, TargetName, PartnerDpsList};
                        _ ->
                            {false, ?T("该boss已被击杀, 无法扫荡")}
                    end;
                _ ->
                    {false, ?T("网络繁忙")}
            end
    end.

%% @doc 一键扫荡
auto_combat(Role, BossId) ->
%%    Count = var:get_var(Role, day, ?var_day_guild_dun_count, guild_dun_data:const(free_time)),
    FId = get_f_id(Role),
    Count = var:get_list_val(Role, day, ?var_day_guild_dun_count_list, FId, guild_dun_data:const(free_time)),

    case Count =< 0 of
        true ->
            case buy_count(Role) of
                {ok, NRole, _, _} ->
                    do_auto_combat(NRole, BossId, 1);
                {false, Msg} ->
                    {false, Msg};
                {false, Msg, _} ->
                    {false, Msg}
            end;
        _ ->
            do_auto_combat(Role, BossId, Count)
    end.
do_auto_combat(Role = #role{id = RId, name = Name, guild_bag = #guild_bag{pid = GPid}}, BossId, Count) ->
    FId = get_f_id(Role),
    case auto_info(Role, BossId) of
        {false, Msg} -> {false, Msg};
        {ok, Dps, MonDpsList, BestPartnerId, TargetName, PartnerDpsList} ->
            {AwardListT, MailList} = get_award_by_dps(Dps, BossId),
            case auto_combat(1, Role, BossId, Dps, MonDpsList, 0, MailList) of
                {false, Msg} -> {false, Msg};
                {DoCount, RoleT2 = #role{m_guild_dun = #m_guild_dun{dps_list = AllDpsLists}}} when DoCount>0 ->
                    AwardList = [{T1, DoCount * T2} || {T1, T2} <- AwardListT],
                    NewAwardList = case is_double() of
                                       {true, _} -> [{ItemId, ItemNum * 2} || {ItemId, ItemNum} <- AwardList];
                                       _ -> AwardList
                                   end,
                    GL = format:val_to_gain(NewAwardList, guild_dun),
                    case role_gain:do(RoleT2, GL) of
                        {false, #gain{msg = Msg}} ->
                            {false, Msg};
                        {ok, Role2} ->
                            log:log_gain(GL, Role, Role2, ?log_guild_dun, util:fbin("公会副本扫荡:bossid:~w, 伤害:~w", [BossId, Dps])),
                            AllDps = Dps * DoCount,
%%                            VarRole = var:set_var(Role2, day, ?var_day_guild_dun_count, max(Count-DoCount, 0)),
                            VarRole = var:set_list_val(Role2, day, ?var_day_guild_dun_count_list, FId, max(Count-DoCount, 0)),
                            MsgLog = util:fbin(?T("扫荡了公会副本, 共造成~w伤害。"), [list_util:keyfind(BossId, AllDpsLists, 0)]),
                            guild_handle:add_guild_log(RId, Name, GPid, MsgLog, ?guild_dun_log),
                            
                            FightEvt = #evt_guild_dun_fight{count = DoCount, boss_id = BossId},
                            Evts = case erlang:get({guild_dun_boss_ko, BossId}) of
                                       ?true -> [FightEvt, #evt_guild_dun_fight_ko{boss_id = BossId}];
                                       _ -> [FightEvt]
                                   end,
                            erlang:erase({guild_dun_boss_ko, BossId}),
                            NewRole = role_trigger:fire([#evt_guild_dun_damage{dps = Dps} | Evts], VarRole),
                            get_info(NewRole),
                            log:save(join, {NewRole, ?LS("功能玩法"), ?LS("公会副本")}),
                            {ok, NewRole, DoCount, AllDps, BestPartnerId, NewAwardList, TargetName, PartnerDpsList}
                    end;
                _ ->
                    {false, ?T("该boss已被击杀, 无法扫荡2")}
            end
    end.

auto_combat(0, Role, _BossId, _Dps, _MonDpsList, DoCount, _MailList) ->
    {DoCount, Role};
auto_combat(Count, Role = #role{id = RId, pid = RolePid, name = Name, guild_bag = #guild_bag{id = Gid, pid = GPid, name = GName}, m_guild_dun = GuildDun = #m_guild_dun{dps_list = DpsLists}}, BossId, Dps, MonDpsList, DoCount, MailList) ->
    case guild_dun_mgr:get_guild_dun(Gid) of
        #guild_dun{boss_list = BossList} ->
            case lists:keyfind(BossId, 1, BossList) of
                {BossId, Hp} when Hp>0 ->
                    OldBossDps = list_util:keyfind(BossId, DpsLists, 0),
                    NewBossDpsLists = lists:keystore(BossId, 1, DpsLists, {BossId, OldBossDps + Dps}),
                    Role2 = Role#role{m_guild_dun = GuildDun#m_guild_dun{dps_list = NewBossDpsLists}},
                    GuildBoosRankInfo = to_guild_dun_rank_role(Role2, BossId),
%%                    guild_dun_rank:info({update, GuildBoosRankInfo, Gid}),
%%                    case guild_dun:add_dps(Gid, Dps, BossId, MonDpsList, ?COMBAT_RESULT_LOSE, GName) of
                    case guild_dun:add_dps(Gid, Dps, BossId, MonDpsList, ?COMBAT_RESULT_LOSE, GName, GuildBoosRankInfo) of
                        true ->
                            %% 击杀了Boss
                            KillMailCount = var:get_var(Role2, day, ?var_day_guild_dun_kill_mail, 0),
                            case KillMailCount < 3 of
                                true ->
                                    Content = ?T("恭喜您在公会副本挑战中，成功对BOSS造成了最后一击，获得额外的终结者奖励。"),
                                    {Assets, Items} = format:split_assets_items(MailList),
                                    Mail = {?T("公会BOSS终结奖励"), Content, Assets, Items, "公会BOSS终结奖励"},
                                    mail:send(RId, Mail);
                                _ ->
                                    skip
                            end,
                            GuildExp = guild_dun_data:get_guild_exp(guild_dun_data:get_f_id(BossId)),
                            do_notice(RId, Name, BossId, GuildExp, Gid),
                            guild:apply(async, GPid, {guild_handle, apply_donate, [{guild_dun, RId, RolePid, 1, GuildExp, 0}]}),
                            erlang:put({guild_dun_boss_ko, BossId}, ?true),
                            guild_member:mems_apply(GPid, all, {guild_member, set, [{set_first}]}),
                            NewRole = var:set_var(Role2, day, ?var_day_guild_dun_kill_mail, KillMailCount + 1),
                            {DoCount + 1, NewRole};
                        false ->
                            auto_combat(Count - 1, Role2, BossId, Dps, MonDpsList, DoCount + 1, MailList);
                        _ -> {false, ?T("扫荡失败")}
                    end;
                _ ->
                    Msg = util:fbin(?T("boss ~w的血量为0"), [BossId]),
                    {false, Msg}
            end;
        _ ->
            {false, ?T("找不到公会副本信息")}
    end.

do_notice(RId, Name, BossId, GuildExp, Gid) ->
    NoticeMsg = color:msg(?T("战报！~ts成功绝杀副本BOSS~ts,公会经验+~ts,大家来领宝箱吧！"),
                               [color:format({name, RId, Name}), 
                                {blue, guild_dun_data:get_boss_name(BossId)}, {green, GuildExp}]),
    notice:broadcast(guild, Gid, sys_guild, NoticeMsg).

%% @doc 挑战公会副本
-spec combat_start(#role{}, pos_integer(), pos_integer(), list(), pos_integer()) -> ok.
combat_start(Role = #role{lev = Lev}, BossId, FormationType, PosInfo, HallowsId) ->
    case check_can_combat([lev, count, formation, guild, boss, unit], Role, #{boss_id => BossId, formation => FormationType, pos_info => PosInfo, hallows_id => HallowsId}) of
        {false, Msg} -> {false, Msg};
        {Hp, UnitId, UnitHpList, BuffLev} ->
            CombatType = ?COMBAT_TYPE_GUILD_DUN,
            FormationLev = formation_lib:get_formation_lev(Role, FormationType),
            FightPos = formation_lib:gen_fight_pos(PosInfo, FormationType),
            DunAttrs = dungeon:buff_attr(Role),
            BuffAttrs = buff_attr(BuffLev) ++ DunAttrs,
            AtkGroup0 = combat_lib:gen_fight_objects(Role, FightPos),
            AtkGroup = sprite_tree:gen_fight_object_type(Role, ?FORMATION_SYS_TYPE_GUILD_DUN) ++ hallows_lib:gen_fight_object(Role, HallowsId) ++ [combat_lib:add_base_attr(FO, BuffAttrs) || FO <- AtkGroup0],
            #unit_data{formation = {BFormationType, BFormationLev}, name = TarName} = unit_data:get(UnitId),
            FId = get_f_id(Role),
            Args = #{
                on_role_combat_end => {?MODULE, combat_over, [{FId, BossId, date:unixtime(), UnitHpList}]}
                ,ext_args => [{cli_ext_args, [BossId]}, {is_show_panel, false}]
                ,formation => [{?COMBAT_GROUP_A, FormationType, FormationLev}, {?COMBAT_GROUP_B, BFormationType, BFormationLev}]
                ,target_role_name => TarName
            },
            case unit_monster:gen_fight_objects(Lev,UnitId) of
                [] -> {false, ?T("怪物配置有问题")};
                [DefendList | _] ->
                    NewDefendList = get_new_hp(DefendList, UnitHpList, Hp, []),
                    case combat_lib:start_combat(Role, CombatType, AtkGroup, [NewDefendList], Args) of
                        {ok, _CombatPid} ->
                            NewRole = role_trigger:fire(#evt_guild_dun_fight{count = 1, boss_id = BossId}, Role),
                            case formation:set_sys_formation(NewRole, ?FORMATION_SYS_TYPE_GUILD_DUN, FormationType, PosInfo, HallowsId) of
                                {ok, NRole} ->
                                    {ok, NRole};
                                _ ->
                                    {ok, NewRole}
                            end;
                        {false, Msg} ->
                            {false, Msg};
                        _ ->
                            {false, ?T("无法发起剧情副本战斗")}
                    end
            end
    end.

buff_attr(BuffLev) ->
    guild_dun_data:get_buff_add_attr(BuffLev).

check_can_combat([lev|Other], Role = #role{lev = Lev}, Cache) ->
    JoinLev = guild_dun_data:const(join_lev),
    case Lev < JoinLev of
        true ->
            {false, ?T("等级不足")};
        _ ->
            check_can_combat(Other, Role, Cache)
    end;
check_can_combat([count|Other], Role, Cache) ->
%%    Count = var:get_var(Role, day, ?var_day_guild_dun_count, guild_dun_data:const(free_time)),
    FId = get_f_id(Role),
    Count = var:get_list_val(Role, day, ?var_day_guild_dun_count_list, FId, guild_dun_data:const(free_time)),
    case Count =< 0 of
        true ->
            {false, ?T("挑战次数不足")};
        _ ->
            check_can_combat(Other, Role, Cache)
    end;
check_can_combat([guild|Other], Role = #role{guild_bag = #guild_bag{id = Gid}}, Cache = #{boss_id := BossId}) ->
    case check_guild_lev(Gid, BossId) of
        false ->
            {false, ?T("公会等级不足")};
        _ ->
            check_can_combat(Other, Role, Cache)
    end;
check_can_combat([boss|Other], Role = #role{guild_bag = #guild_bag{id = Gid}}, Cache = #{boss_id := BossId}) ->
    case guild_dun_mgr:get_guild_dun(Gid) of
        #guild_dun{boss_list = BossListT, buff_lev = BuffLev, unit_hp = UnitHp} ->
            BossList = ref_boss_hp(BossListT, []),
            case lists:keyfind(BossId, 1, BossList) of
                {BossId, Hp} when Hp>0 ->
                    check_can_combat(Other, Role, Cache#{unit_hp => UnitHp, hp => Hp, buff_lev => BuffLev});
                _ ->
                    {false, ?T("该BOSS已被击杀")}
            end;
        _ ->
            {false, ?T("参数错误")}
    end;
check_can_combat([unit|Other], Role, Cache = #{boss_id := BossId, unit_hp := UnitHp}) ->
    case guild_dun_data:get_unit_id(BossId) of
        undefine -> {false, ?T("参数错误")};
        UnitId ->
            case lists:keyfind(BossId, 1, UnitHp) of
                false ->
                    {false, ?T("参数错误")};
                {BossId, UnitHpList} ->
                    check_can_combat(Other, Role, Cache#{unit_id => UnitId, unit_hp_list => UnitHpList})
            end
    end;
check_can_combat([formation|Other], Role, Cache = #{formation := FormationType, pos_info := PosInfo, hallows_id := HallowsId}) ->
    case formation:check_formation_pos_info(Role, FormationType, PosInfo, HallowsId, ?FORMATION_SYS_TYPE_GUILD_DUN) of
        {false, Reason} ->
            {false, Reason};
        {ok, []} ->
            {false, ?T("至少需要上阵一个英雄")};
        {ok, _NewPosInfo} ->
            check_can_combat(Other, Role, Cache)
    end;
check_can_combat([], _Role, #{hp := Hp, unit_id := UnitId, unit_hp_list := UnitHpList, buff_lev := BuffLev}) ->
    {Hp, UnitId, UnitHpList, BuffLev}.

get_new_hp([], _UnitHpList, _Hp, L) ->
    L;
get_new_hp([FightObject = #fight_object{object_bid = MonBid}|DefendList], UnitHpList, Hp1, L) ->
    case lists:keyfind(MonBid, 1, UnitHpList) of
        false ->
            get_new_hp(DefendList, UnitHpList, Hp1, [FightObject|L]);
        {_, _Hp} ->
            NewFightObject = FightObject#fight_object{hp = max(Hp1, 1)},
            get_new_hp(DefendList, UnitHpList, Hp1, [NewFightObject|L])
    end.

to_guild_dun_rank_role(Role = #role{id = Id, face_id = FaceId, lev = Lev, name = Name, power = Power, m_guild_dun = #m_guild_dun{dps_list = DpsLists},
    guild_bag = #guild_bag{name = GName}, m_avatar = #m_avatar{used = AvatarBaseId}, m_look = #m_look{use_id = LookId}}, BossId) ->
    BossDps = list_util:keyfind(BossId, DpsLists, 0),
    {_, FaceFile, FaceUpdateTime} = role_face:face_info(Role),
    #guild_dun_rank_role{r_id = Id, name = Name, avatar_bid = AvatarBaseId, lev = Lev, face_id = FaceId, power = Power,
            family_name = GName, boss_id = BossId, all_dps = BossDps, time = date:unixtime(), look_id = LookId, face_update_time = FaceUpdateTime, face_file = FaceFile}.

%% @doc 挑战公会副本
-spec combat_over(#role{}, #combat_result{}, pos_integer(), tuple()) -> ok.
combat_over(RoleT = #role{id = RId, pid = RolePid, name = Name,  m_guild_dun = GuildDun = #m_guild_dun{dps_list = DpsLists}, guild_bag = #guild_bag{id = Gid, pid = GPid, name = GName}},
            #combat_result{total_hurt = Dps, hurt_statistics_a = PartnerDpsList,  hurt_statistics = HurtStatistics, b_stat_info = MonRemainHp, result = Result}, #combat{target_role_name = TargetName}, {Fid, BossId, _StartTime, UnitHpList}) ->
%%    Dps = lists:sum([DpsTemp||{_, DpsTemp}<-PartnerDpsList]),
    {AwardList, MailList} = get_award_by_dps(Dps, BossId),
    OldBossDps = list_util:keyfind(BossId, DpsLists, 0),
    NewBossDpsLists = lists:keystore(BossId, 1, DpsLists, {BossId, OldBossDps + Dps}),
    RoleT2 = RoleT#role{m_guild_dun = GuildDun#m_guild_dun{dps_list = NewBossDpsLists}},
    GuildBoosRankInfo = to_guild_dun_rank_role(RoleT2, BossId),
%%    guild_dun_rank:info({update, GuildBoosRankInfo, Gid}),
    KillMailCount = var:get_var(RoleT2, day, ?var_day_guild_dun_kill_mail, 0),
    Role =
%%    case guild_dun:add_dps(Gid, Dps, BossId, PartnerDpsList, Result, GName) of
    case guild_dun:add_dps(Gid, Dps, BossId, PartnerDpsList, Result, GName, GuildBoosRankInfo) of
         true when KillMailCount < 3 ->
            %% 击杀了Boss
            Content = ?T("恭喜您在公会副本挑战中，成功对BOSS造成了最后一击，获得额外的终结者奖励。"),
            {Assets, Items} = format:split_assets_items(MailList),
            Mail = {?T("公会BOSS终结奖励"), Content, Assets, Items, "公会BOSS终结奖励"},
            mail:send(RId, Mail),
            GuildExp = guild_dun_data:get_guild_exp(guild_dun_data:get_f_id(BossId)),
            do_notice(RId, Name, BossId, GuildExp, Gid),
            guild:apply(async, GPid, {guild_handle, apply_donate, [{guild_dun, RId, RolePid, 1, GuildExp, 0}]}),
             role_trigger:async_fire(RoleT2, #evt_guild_dun_fight_ko{}),
             var:set_var(RoleT2, day, ?var_day_guild_dun_kill_mail, KillMailCount + 1);
        _ ->
            RoleT2
    end,
    NewAwardList = case is_double() of
                    {true, _} -> [{ItemId, ItemNum * 2} || {ItemId, ItemNum} <- AwardList];
                    _ -> AwardList
                end,
    GL = format:val_to_gain(NewAwardList, guild_dun),
    Role2 = case role_gain:do(Role, GL) of
                {false, _} ->
                    Role;
                {ok, RoleTemp} ->
                    RoleTemp
            end,
    log:log_gain(GL, Role, Role2, ?log_guild_dun, util:fbin("公会副本挑战:bossid:~w, 伤害:~w", [BossId, Dps])),

%%    CombatCount = var:get_var(Role, day, ?var_day_guild_dun_count, guild_dun_data:const(free_time)),
%%    NewRole = var:set_var(Role2, day, ?var_day_guild_dun_count, max(CombatCount-1, 0)),
    CombatCount = var:get_list_val(Role2, day, ?var_day_guild_dun_count_list, Fid, guild_dun_data:const(free_time)),
    Role3 = var:set_list_val(Role2, day, ?var_day_guild_dun_count_list, Fid, max(CombatCount-1, 0)),
    FidCombatCount = var:get_list_val(Role3, other, ?var_other_guild_dun_count_list, Fid, 0),
    NewRole = var:set_list_val(Role3, other, ?var_other_guild_dun_count_list, Fid, FidCombatCount+1),
    Msg = util:fbin(?T("攻击第~w章公会BOSS~w次，共造成~w伤害。"), [Fid, FidCombatCount+1, OldBossDps + Dps]),
    guild_handle:add_guild_log(RId, Name, GPid, Msg, ?guild_dun_log),

    BestPartnerId = case lists:reverse(lists:keysort(2, PartnerDpsList)) of
                        [{BestPartnerIdTemp, _}|_] -> BestPartnerIdTemp;
                        _ -> 0
                    end,
    DoList = var:get_var(NewRole, day, ?var_day_guild_dun_combat, []),
    VarRole = var:set_var(NewRole, day, ?var_day_guild_dun_combat, lists:keystore(BossId, 1, DoList, {BossId, Dps, PartnerDpsList, BestPartnerId, TargetName, HurtStatistics})),
    get_info(VarRole),
    log:save(join, {VarRole, ?LS("功能玩法"), ?LS("公会副本")}),
    sys_conn:pack_send(21309, {BossId, Dps, BestPartnerId, NewAwardList, TargetName, HurtStatistics}),
    guild_member:mems_apply(GPid, all, {guild_member, set, [{set_first}]}),
    TriggerRole = role_trigger:fire(#evt_guild_dun_damage{dps = Dps}, VarRole),
    {ok, TriggerRole}.
get_award_by_dps(Dps, BossId) ->
    FId = guild_dun_data:get_f_id(BossId),
    {_, AwardList, BaseList, _} = guild_dun_data:get_award(FId),
    {[{Id, min(Max, (Base + trunc(math:pow(Dps, PowNum0/1000) * Amplify0/1000)))}|| {Id, Base, Max, PowNum0, Amplify0} <- AwardList], BaseList}.


%% @doc 请求公会副本首通奖励数据
get_award_info(Role = #role{}) ->
    #role{m_guild_dun = #m_guild_dun{first_list = List}} = reset_first(Role),
    lists:reverse(List).

%% @doc 领取公会副本首通奖励
get_award(Role = #role{m_guild_dun = MGuildDun = #m_guild_dun{first_list = List}, guild_bag = #guild_bag{id = Gid}}, FId) ->
    case lists:keyfind(FId, 1, List) of
        {FId, 2} -> {false, ?T("已领取该章节奖励")};
        {FId, 1} ->
            {_, _, _, FirstList} = guild_dun_data:get_award(FId),
            GL = format:val_to_gain(FirstList, guild_dun_frist_award),
            case role_gain:do_notice(Role, GL) of
                {false, #gain{msg = Msg}} ->
                    {false, Msg};
                {ok, Role1} ->
                    log:log_gain(GL, Role, Role1, ?log_guild_dun, util:fbin("领取公会副本首通奖励,公会ID:~w,章节ID:~w", [Gid, FId])),
                    NewMGuildDun = MGuildDun#m_guild_dun{first_list = lists:keystore(FId, 1, List, {FId, 2})},
                    NewRole = Role1#role{m_guild_dun = NewMGuildDun},
                    sys_conn:pack_send(21320, {get_award_info(NewRole)}),
                    {ok, NewRole}
            end;
        _ ->
            case guild_dun_mgr:get_guild_dun(Gid) of
                #guild_dun{max_id = MaxId} when MaxId>=FId ->
                    {_, _, _, FirstList} = guild_dun_data:get_award(FId),
                    GL = format:val_to_gain(FirstList, guild_dun_frist_award),
                    case role_gain:do_notice(Role, GL) of
                        {false, #gain{msg = Msg}} ->
                            {false, Msg};
                        {ok, Role1} ->
                            log:log_gain(GL, Role, Role1, ?log_guild_dun, util:fbin("领取公会副本首通奖励,公会ID:~w,章节ID:~w", [Gid, FId])),
                            NewMGuildDun = MGuildDun#m_guild_dun{first_list = lists:keystore(FId, 1, List, {FId, 2})},
                            NewRole = Role1#role{m_guild_dun = NewMGuildDun},
                            sys_conn:pack_send(21320, {get_award_info(NewRole)}),
                            {ok, NewRole}
                    end;
                _ ->
                    {false, ?T("未达到领取条件")}
            end
    end.

%% 重置首通领取状态
-spec reset_first(#role{}) ->#role{}.
reset_first(Role = #role{m_guild_dun = MGuildDun = #m_guild_dun{first_list = List}, guild_bag = #guild_bag{id = Gid}}) ->
    AllList = guild_dun_data:get_all_fid(),
    case guild_dun_mgr:get_guild_dun(Gid) of
        #guild_dun{max_id = MaxId} ->
            Fun = fun(AwardId, Acc) ->
                case lists:keyfind(AwardId, 1, List) of
                    false ->
                        case MaxId >= AwardId of
                            true  -> [{AwardId, 1}|Acc];
                            _ -> [{AwardId, 0}|Acc]
                        end;
                    {_, 1} when AwardId > MaxId ->
                        [{AwardId, 0}|Acc];
                    {_, 0} when MaxId >= AwardId ->
                        [{AwardId, 1}|Acc];
                    {_, Status} ->
                        [{AwardId, Status}|Acc]
                end
            end,
            NewList = lists:foldl(Fun, [], AllList),
            Role#role{m_guild_dun = MGuildDun#m_guild_dun{first_list = NewList}};
        _ ->
            Role
    end.

%% @doc 是否双倍经验
-spec clean_dps(#role{}) -> ok.
clean_dps(Role = #role{m_guild_dun = GuildDun}) ->
    Role#role{m_guild_dun = GuildDun#m_guild_dun{dps_list = []}}.

%% @doc 是否双倍经验
-spec push_is_double(#role{}) -> ok.
push_is_double(_Role) ->
    Flag =
        case is_double() of
            {true, EndTimes} ->
                role:set_ms_timer(guild_dun_push_is_double, EndTimes * 1000, {?MODULE, push_is_double, []}),
                ?true;
            _ ->
                ?false
        end,
    sys_conn:pack_send(21322, {Flag}),
    ok.
is_double() -> false.
%%is_double() ->
%%    Now = date:unixtime(),
%%    Times = guild_dun_data:const(double_time),
%%    case get_double_time(Times, Now) of
%%        false ->
%%            false;
%%        EndTimes ->
%%            {true, EndTimes}
%%    end.
%%get_double_time([], _Now) ->
%%    false;
%%get_double_time([{StartTime, EndTime} | Other], Now) ->
%%    Time1 = date:next_diff(StartTime),
%%    Time2 = date:next_diff(EndTime),
%%    case Time2 >= Time1 of
%%        true ->
%%            get_double_time(Other, Now);
%%        _ ->
%%            Time2
%%    end.

%% 公会副本集结
-spec assemble(#role{}) -> ok | {false, bitstring()}.
assemble(#role{id = RoleId, name = Name, guild_bag = #guild_bag{post = Post, id = GId, pid = GPid}}) ->
    case guild_dun:assemble(GId, Post) of
        {false, Msg, AssembleTime} ->
            {false, Msg, AssembleTime};
        {ok, AssembleTime} ->
            PushFun = fun(R = #role{id = PushRoleId}) ->
                case PushRoleId =:= RoleId of
                    false ->
                        notice_below:send(R, guild_dun, [], []),
                        role:pack_send(R, 21323, {?true, ?T(""), AssembleTime}),
                        ok;
                    _ ->
                        ok
                end
            end,
            case Post =:= ?guild_post_leader of
                true ->
                    Msg = color:msg(?T("会长~ts吹响了集结的号角，号召公会里的勇士来挑战公会副本，挑战可获丰厚奖励！~ts"), [{name, RoleId, Name},{href, {?click_type_guild_dun_assemble, deep_green, [], ?T("【我要挑战】")}}]),
                    notice:broadcast(guild, GId, sys_guild, Msg);
                _ ->
                    Msg = color:msg(?T("副会长~ts吹响了集结的号角，号召公会里的勇士来挑战公会副本，挑战可获丰厚奖励！~ts"), [{name, RoleId, Name},{href, {?click_type_guild_dun_assemble, deep_green, [], ?T("【我要挑战】")}}]),
                    notice:broadcast(guild, GId, sys_guild, Msg)
            end,
            guild_member:mems_apply(GPid, all, {PushFun, []}),
            {ok, AssembleTime};
        _ -> {false, ?T("发起集结超时"), 0}
    end.
