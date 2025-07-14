%%----------------------------------------------------
%% 副本相关
%% @author whjing2011@gmail.com
%%----------------------------------------------------
-module(dungeon).
-export([
    init/0
    ,login/1
    ,online/1
    ,offline/1
    ,check_hook/1
    ,five_flush/1
    ,push/1
    ,push_base/1
    ,push_hook/1
    ,push_item_speed/1
    ,get_item_speed/1
    ,gm/2
    ,make/1
    ,apply_make/2
    ,auto_combat/1
    ,combat/2
    ,combat_over/4
    ,fast_combat/1
    ,auto/3
    ,get_dun/2
    ,max_dun_id/1
    ,apply_hook_timer/1
    ,get_hook/1
    ,push_ext_reward/1
    ,get_ext_reward/2
    ,is_pass/2
    ,set_buff_timer/1
    ,apply_buff_timeout/1
    ,buff_attr/1
    ,push_buff/1
    ,add_buff/1
    ,get_chapter_award/3
    ,notice_msg/2
]).
-export([
    ref_holiday_hd_3010_func_drop/1
    ,ref_hd_func_drop/0
]).
-include("common.hrl").
-include("role.hrl").
-include("dungeon.hrl").
-include("timer.hrl").
-include("combat.hrl").
-include("log.hrl").
-include("var.hrl").
-include("gain.hrl").
-include("vip.hrl").
-include("drop.hrl").
-include("assets.hrl").
-include("game_assets.hrl").
-include("trigger.hrl").
-include("package.hrl").
-include("item.hrl").
-include("buff.hrl").
-include("avatar.hrl").
-include("role_misc.hrl").
-include("drama.hrl").
-include("holiday.hrl").
-include("privilege.hrl").
-include("holiday_return.hrl").
-include("role_auth.hrl").
-include("personal_push.hrl").

%% @doc 修复白雪献礼活动提前掉落bug
-spec ref_holiday_hd_3010_func_drop(#role{}) -> {ok, #role{}}.
ref_holiday_hd_3010_func_drop(Role = #role{id = Id, name = Name, holiday_assets = L, m_dungeon = MDungeon = #m_dungeon{acc_hook_items = AccHookItems}}) ->
    case holiday_lib:get_open_holiday(Role, [?hd_3010_func_drop, ?hd_93010_func_drop, ?hd_993010_func_drop]) of
        #holiday{} ->
            {ok, Role};
        _ ->
            AssetsNum = list_util:keyfind(80102, L, 0),
            case list_util:keyfind(80102, L, 0) of
                AssetsNum when AssetsNum > 0 ->
                    Loss = format:val_to_loss([{80102, AssetsNum}], holiday_item),
                    case role_gain:do(Role, Loss) of
                        {ok, NRole} ->
                            log:log_gain(Loss, Role, NRole, ?LS("白雪献礼活动bug处理"), util:fbin("白雪献礼活动bug掉落数量:~w", [AssetsNum])),

                            Content = util:fbin(?T("亲爱的冒险者大人：\n        您当前一共拥有「冬日雪花」<div fontcolor=#289b15>~w</div>个，现已全部为您等价兑换成「星命纹章」（可在限时兑换活动中使用），请查收确认\n"), [AssetsNum]),

                            {MailAssets, MailItems} = format:split_assets_items([{80101, AssetsNum}]),
                            Mail = {?T("「冬日雪花」兑换处理结果"), Content, MailAssets, MailItems, ?T("「冬日雪花」兑换处理结果"), ?day_s(2)+date:unixtime()},
                            {ok, NewRole} = mail:add(NRole, Mail),

                            ?ERR("[~ts]白雪献礼活动bug处理, id:~w, 数量:~w", [Name, Id, AssetsNum]),

                            NewMDungeon = MDungeon#m_dungeon{acc_hook_items = lists:keydelete(80102, 1, AccHookItems)},
                            {ok, NewRole#role{m_dungeon = NewMDungeon}};
                        {false, #loss{msg = Msg}} ->
                            ?ERR("角色id:~w, 修复白雪献礼掉落异常时出错:~ts", [Id, Msg]),
                            {ok, Role}
                    end;
                _ ->
                    {ok, Role}
            end
    end.
ref_hd_func_drop() ->
    role_group:apply(world, {?MODULE, ref_holiday_hd_3010_func_drop, []}).

%% @doc 数据初始化
-spec init() -> #m_dungeon{}.
init() -> #m_dungeon{}.

%% @doc 登录处理
-spec login(#role{}) -> {ok, #role{}}.
%% login(Role = #role{platform = <<"verifyios">>, m_dungeon = MDungeon = #m_dungeon{max_dun_id = 0, list = []}}) ->
%%     Mode = 1,
%%     MaxChapterId = util:rand(3, 7),
%%     MaxDunId = util:rand_list(dungeon_data:list({Mode, MaxChapterId})),
%%     ChaptherMaxDunId = lists:max(dungeon_data:list({Mode, MaxChapterId})),
%%     ChapterList = [#dun_chapter{id = ChapterId, status = util:if_true(ChapterId < MaxChapterId orelse MaxDunId =:= ChaptherMaxDunId, ?true, ?false), list = [#dungeon{id = DunId, status = ?dun_status_finish} || DunId <- dungeon_data:list({Mode,ChapterId}), DunId >= MaxDunId]} || ChapterId <- lists:seq(1, MaxChapterId)],
%%     NewLev = util:rand(60, 110),
%%     NRole = Role#role{lev = NewLev, m_dungeon = MDungeon#m_dungeon{list = [{Mode, ChapterList}], dun_id = MaxDunId, mode = Mode, max_dun_id = MaxDunId, chapter_id = MaxChapterId}},
%%     login(NRole);
login(Role = #role{m_dungeon = MDungeon = #m_dungeon{list = ModeList, max_dun_id = MaxDunId}, assets = Assets}) when MaxDunId > 0 ->
    Role1 = login_set_make_timer(ModeList, Role),
    Role2 = set_buff_timer(Role1),
%%    NewChapterAwards = do_ref_chapter_awards(Role, ModeList, ChapterAwards, []),
    NewMDungeon = MDungeon#m_dungeon{chapter_awrads = []},
    Role3 = Role2#role{m_dungeon = NewMDungeon},
    NRole =
    case dungeon_data:get(MaxDunId) of
        #dungeon_data{energy_max = NewEnergyMax} ->
            Role3#role{assets = Assets#assets{energy_max = NewEnergyMax}};
        _ ->
            Role3
    end,
    {ok, NRole};
login(Role = #role{m_dungeon = MDungeon = #m_dungeon{max_dun_id = MaxDunId}, assets = Assets}) when MaxDunId =:= 0 ->
%%    NewChapterAwards = do_ref_chapter_awards(Role, ModeList, ChapterAwards, []),
    NewMDungeon = MDungeon#m_dungeon{chapter_awrads = []},
    #dungeon_data{energy_max = DefaultEnergy} = dungeon_data:get(?dun_first_id),
    NRole = Role#role{m_dungeon = NewMDungeon, assets = Assets#assets{energy_max = DefaultEnergy}},
    {ok, NRole};
login(_Role) ->
    ok.
%%do_ref_chapter_awards(_Role, [], _ChapterAwards, []) ->
%%    [{1, [{Id, 0} || {Id, _} <- dungeon_data:get_awards_by_chapter(1)]}];
%%do_ref_chapter_awards(_Role, [], _ChapterAwards, L) ->
%%    L;
%%do_ref_chapter_awards(Role, [{_, List} | ModeList], ChapterAwards, L) ->
%%    List2 = [Id || #dun_chapter{id = Id} <- List],
%%    List3 = do_ref_chapter_awards2(Role, List2, ChapterAwards, L),
%%    do_ref_chapter_awards(Role, ModeList, ChapterAwards, List3).
%%do_ref_chapter_awards2(_Role, [], _ChapterAwards, L) ->
%%    L;
%%do_ref_chapter_awards2(Role, [Id | Other], ChapterAwards, L) ->
%%    AwardList = list_util:keyfind(Id, ChapterAwards, []),
%%    List = dungeon_data:get_awards_by_chapter(Id),
%%    Fun = fun({AwardId, DunId}, Acc) ->
%%            case lists:keyfind(AwardId, 1, AwardList) of
%%                {_, ?dun_chapter_award_finish} -> [{AwardId, ?dun_chapter_award_finish} | Acc];
%%                _ ->
%%                    Status = util:if_true(is_pass(Role, DunId), ?dun_chapter_award_award, ?dun_chapter_award_none),
%%                    [{AwardId, Status} | Acc]
%%            end
%%          end,
%%    List2 = lists:foldl(Fun, [], List),
%%    do_ref_chapter_awards2(Role, Other, ChapterAwards, [{Id, List2} | L]).
login_set_make_timer([], Role) ->
    Role;
login_set_make_timer([{_Mode, ChapterList} | T], Role) ->
    login_set_make_timer(T, login_set_make_timer(ChapterList, Role));
login_set_make_timer([#dun_chapter{list = DunList} | T], Role) ->
    login_set_make_timer(T, login_set_make_timer(DunList, Role));
login_set_make_timer([#dungeon{id = DunId, status = ?dun_status_makeing, cool_time = CoolTime} | T], Role) ->
    NRole = role_timer:set(#timer{id = {dungeon_make_timer,DunId}, timeout = max(1, (CoolTime-date:unixtime())*1000), m = ?MODULE, f = apply_make, a = [DunId]}, Role),
    login_set_make_timer(T, NRole);
login_set_make_timer([_ | T], Role) ->
    login_set_make_timer(T, Role).

%% @doc 上线准备好处理
online(Role = #role{m_vip = #m_vip{lev = _VipLev}, lev = OldLev, m_dungeon = MDungeon = #m_dungeon{max_dun_id = MaxDunId, last_hook_time = LastHookTime, auto_combat_id = AutoId, auto_combat_items = AutoItems, acc_hook_time = AccHookTime, acc_hook_items = AccHookItems}}) when MaxDunId > 0 andalso LastHookTime > 0 ->
    Now = date:unixtime(),
    NTime = min(min(Now - LastHookTime, get_profit_time_max(Role)), get_profit_time_max(Role) - AccHookTime),
    %% NTime = util:round(util:if_true(VipLev > 0, Time * 1.05, Time)),
    BaseNum = util:floor(NTime / 60),
    DropNum = NTime div 60,
    ?DEBUG("====~ts====start===time=~w, base_num=~w, drop_num=~w", [Role#role.name, NTime, BaseNum, DropNum]),
    Role1 = set_hook_timer(Role),
    case BaseNum > 0 of 
        true ->
            {VipRio, HonorRio} = get_rio(Role),
            AddRio = HonorRio + VipRio,
%%            RandCount = get_rand_count(DropNum, AddRio, 0),
            NowHookEnergy = list_util:keyfind(?assets_energy, AccHookItems, 0),
            AllItems = gen_hook_reward(Role, MaxDunId, AddRio, BaseNum, DropNum, skip, NowHookEnergy),
            NewHookItems = item_lib:merge(AllItems, AccHookItems),
            NewAccHookTime = AccHookTime + BaseNum * 60,
            NRole = Role1#role{m_dungeon = MDungeon#m_dungeon{last_hook_time = Now, drop_idx = 0, auto_combat_id = 0, auto_combat_num = 0, auto_combat_items = [], acc_hook_time = NewAccHookTime, acc_hook_items = NewHookItems}},
            ?DEBUG("====~ts====end==time=~w, base_num=~w, drop_num=~w", [Role#role.name, NTime, BaseNum, DropNum]),
            %% GL = format:item_split_by_overlap( format:val_to_gain(AllItems, dun_fast_combat) ),
            %% {ok, NRole = #role{lev = NewLev}, GainOpt} = role_gain:do(Role1, GL, #gain_loss_opts{is_continue = true}), 
            %% sys_conn:pack_send(13007, {1, MaxDunId, Time, OldLev, NewLev, world_lev:recalc_list_exp(Role, item_lib:merge(AutoItems, AllItems)), AutoId, MaxDunId, 0, 0, 0, 0}),
            %% log:log_gain(GainOpt, Role, NRole, ?l
            %% og_dungeon, util:fbin("离线扫荡dunid:~w,num:~w", [MaxDunId, Time])),
            {ok, NRole};
        _ ->
            NRole = Role1#role{m_dungeon = MDungeon#m_dungeon{last_hook_time = Now, drop_idx = 0, auto_combat_id = 0, auto_combat_num = 0, auto_combat_items = []}},
            {ok, NRole}
    end;
online(_Role) ->
    ok.

%% @doc 检查收集信息
-spec check_hook(#role{}) -> ok.
check_hook(#role{platform = <<"verifyios">>}) ->
    ok;
check_hook(#role{m_dungeon = #m_dungeon{acc_hook_time = AccHookTime}}) ->
    case  AccHookTime >= dungeon_data:get_const(income_receipt_time) of
        true -> sys_conn:pack_send(13019, {});
        _ -> pass 
    end,
    ok.

%% @doc 领取章节奖励
-spec get_chapter_award(#role{}, pos_integer(), pos_integer()) -> {ok, #role{}, 0|1|2} | {false, binary(), 0 | 1 | 2}.
get_chapter_award(Role = #role{m_dungeon = MDungeon = #m_dungeon{chapter_awrads = AllList}}, ChapterId, AwardId) ->
    AwardList = list_util:keyfind(ChapterId, AllList, []),
    case lists:keyfind(AwardId, 1, AwardList) of
        {_, ?dun_chapter_award_finish} ->
            {false, ?T("奖励已领取"), ?dun_chapter_award_finish};
        {_, ?dun_chapter_award_none} ->
            {false, ?T("未达到领取条件"), ?dun_chapter_award_none};
        {_, ?dun_chapter_award_award} ->
            Award = dungeon_data:get_chapter_award(AwardId),
            Gain = format:val_to_gain(Award, get_chapter_award),
            case role_gain:do_notice(Role, Gain) of
                {ok, NRole} ->
                    log:log_gain(Gain, Role, NRole, ?LS("副本章节奖励"), util:fbin("领取章节奖励:~w", [AwardId])),
                    NewAwardList = lists:keystore(AwardId, 1, AwardList, {AwardId, ?dun_chapter_award_finish}),
                    NewAllList = lists:keystore(ChapterId, 1, AllList, {ChapterId, NewAwardList}),
                    NewMDungeon = MDungeon#m_dungeon{chapter_awrads = NewAllList},
                    NewRole = NRole#role{m_dungeon = NewMDungeon},
                    {ok, NewRole, ?dun_chapter_award_finish};
                {false, #gain{msg = Msg}} ->
                    {false, Msg, ?dun_chapter_award_award}
            end;
        _ ->
            {false, ?T("没有该奖励"), 0}
    end.

%% @doc 退出登录处理
-spec offline(#role{}) -> {ok, #role{}} | ok.
offline(Role = #role{m_dungeon = MDungeon = #m_dungeon{max_dun_id = MaxDunId}}) when MaxDunId > 0 ->
    Role1 = role_timer:del(dungeon_hook_timer, Role),
    {ok, Role1#role{m_dungeon = MDungeon#m_dungeon{last_hook_time = date:unixtime()}}};
offline(_Role) ->
    ok.

%% @doc 5点更新处理
-spec five_flush(#role{}) -> {ok, #role{}}.
five_flush(Role = #role{m_dungeon = MDungeon = #m_dungeon{list = ModeList}}) ->
    NewModeList = [{Mode, [C#dun_chapter{list = [D#dungeon{auto_num = 0} || D <- Duns]} || C = #dun_chapter{list = Duns} <- Chapters]} || {Mode, Chapters} <- ModeList],
    NRole = Role#role{m_dungeon = MDungeon#m_dungeon{list = NewModeList}},
    push(NRole),
    {ok, NRole}.

%% @doc 推送角色信息
-spec push(#role{}) -> ok.
push(Role = #role{m_dungeon = #m_dungeon{mode = Mode, chapter_id = ChapterId, dun_id = DunId, max_dun_id = MaxDunId, list = ModeList, is_first = IsFirst}}) ->
    ChapterList = list_util:keyfind(Mode, ModeList, []),
    #dun_chapter{list = DunList} = list_util:keyfind(ChapterId, #dun_chapter.id, ChapterList, #dun_chapter{}),
    #dungeon{status = Status, cool_time = CoolTime} = list_util:keyfind(DunId, #dungeon.id, DunList, #dungeon{}),
    CliList = [{Mode1, [{CId, ChapterStatus, [{DId, DStatus, CoolT, AutoNum} 
               || #dungeon{id = DId, status = DStatus, cool_time = CoolT, auto_num = AutoNum} <- Duns]} 
               || #dun_chapter{id = CId, status = ChapterStatus, list = Duns} <- Chapters]} 
               || {Mode1, Chapters} <- ModeList],
    AutoNum = var:get_var(Role, five, ?var_day_five_dungeon_auto),
    sys_conn:pack_send(13000, {Mode, ChapterId, DunId, Status, IsFirst, CoolTime, MaxDunId, AutoNum, dungeon_data:get_const(swap_time), CliList}),
    ?DEBUG("====dun_id=~w, max_dun_id=~w", [DunId, MaxDunId]),
    ok.

%% @doc 推送基本信息
-spec push_base(#role{}) -> ok.
push_base(Role = #role{m_dungeon = #m_dungeon{fast_combat_add_time = AddTime}, misc = #role_misc{dun_auto_num = AutoNum}}) ->
    N = var:get_var(Role, day, ?var_day_dungeon_fast_combat),
    FreeN = var:get_var(Role, day, ?var_day_dungeon_fast_combat_free),
    PN = var:get_var(Role, day, ?var_day_dungeon_fast_combat_by_privilege),
    N2 = var:get_var(Role, five, ?var_day_five_dungeon_auto),
    WN = var:get_var(Role, day, ?var_day_dungeon_fast_combat_by_holiday),
    IsAutoCombat = util:if_true(AutoNum > 0, 1, 0),
    IsPrivilege = privilege:is_effect(Role, ?privilege_fast_combat),
    HdFreeNum = util:if_true(is_open_holiday(Role) =:= 1, dungeon_data:get_const(hd_fast_combat_free_time), 0),
    FreeNum = dungeon_data:get_const(quick_swap_free_times) + util:if_true(IsPrivilege, ?privilege_fast_combat_free_num, 0) + HdFreeNum,
    IsHoliday = is_open_holiday(Role),
    sys_conn:pack_send(13006, {N, max_fast_combat(Role), N2, dungeon_data:get_const(swap_time), IsAutoCombat, AddTime, WN, PN, max(0, FreeNum - FreeN), IsHoliday}),
    ok.

%% @doc 推送挂机信息
-spec push_hook(#role{}) -> ok.
push_hook(#role{m_dungeon = #m_dungeon{acc_hook_time = AccHookTime, acc_hook_items = AccHookItems}}) ->
    ShowItemId = [5, 1, 7, 22],
    AccHookItems0 = [list_util:keyfind(ItemId, 1, AccHookItems, {ItemId, 0}) || ItemId <- ShowItemId],
    sys_conn:pack_send(13017, {AccHookTime, AccHookItems0}),
    ok.

%% @doc 推送当前关卡信息
-spec push_now(#role{}) -> ok.
push_now(Role = #role{m_dungeon = #m_dungeon{mode = Mode, chapter_id = ChapterId, dun_id = DunId, max_dun_id = MaxDunId, is_first = IsFirst}}) ->
    {ok, #dungeon{status = Status, cool_time = CoolTime}} = get_dun(Role, DunId),
    sys_conn:pack_send(13001, {Mode, ChapterId, DunId, Status, IsFirst, CoolTime, MaxDunId}),
    ?DEBUG("====dun_id=~w, max_dun_id=~w", [DunId, MaxDunId]),
    ok.

%% @doc 推送道具产出速度
-spec push_item_speed(#role{}) -> ok.
push_item_speed(Role) ->
    sys_conn:pack_send(10528, get_item_speed(Role)),
    ok.
get_item_speed(#role{m_dungeon = #m_dungeon{max_dun_id = MaxDunId}}) when MaxDunId > 0 ->
    #dungeon_data{hook_drop_ids = DropIds, hook_items = HookItems} = dungeon_data:get(max(MaxDunId, ?dun_first_id)),
    Sec = case DropIds of 
        [DropId | _] -> 
            #drop_total{second_r = R2, third_r = R3} = drop_data:get(DropId),
            round(60 * 1 / (1-(1-R2/10000) * (1-R3/10000)));
        _ -> 0
    end,
    MinuExp = list_util:keyfind(?assets_exp, HookItems, 1) * 10,
    {Sec, MinuExp};
get_item_speed(_Role) ->
    {0, 0}.

%% @doc gm命令接口
-spec gm(#role{}, tuple()) -> {ok, #role{}}.
gm(Role = #role{m_dungeon = MDungeon = #m_dungeon{list = ModeList, dun_id = OldDunId}}, {open_all, Mode}) ->
    ChapterList = [#dun_chapter{id = ChapterId, status = ?true, list = [#dungeon{id = DunId, status = ?dun_status_finish} || DunId <- dungeon_data:list({Mode,ChapterId})]} || ChapterId <- dungeon_data:list_chapter(Mode)],
    NewModeList = lists:keystore(Mode, 1, ModeList, {Mode, ChapterList}),
    MaxDunId = lists:max(dungeon_data:list({Mode,lists:max(dungeon_data:list_chapter(Mode))})),
    #dungeon_data{chapter_id = MaxChapterId} = dungeon_data:get(MaxDunId),
    Role1 = role_timer:del({dungeon_make_timer,OldDunId}, Role),
    NRole = Role1#role{m_dungeon = MDungeon#m_dungeon{list = NewModeList, dun_id = MaxDunId, mode = Mode, max_dun_id = MaxDunId, chapter_id = MaxChapterId}},
    push(NRole),
    push_ext_reward(NRole),
    push_item_speed(NRole),
    {ok, set_hook_timer(NRole)};
gm(Role = #role{m_dungeon = MDungeon = #m_dungeon{list = ModeList, mode = Mode, chapter_id = ChapterId, dun_id = OldDunId}}, {chapter_open}) ->
    ChapterList = list_util:keyfind(Mode, ModeList, []),
    DunList = [#dungeon{id = DunId, status = ?dun_status_finish} || DunId <- dungeon_data:list({Mode,ChapterId})],
    Chapter = #dun_chapter{id = ChapterId, status = ?true, list = DunList},
    NewChapterList = lists:keyreplace(ChapterId, #dun_chapter.id, ChapterList, Chapter),
    NewModeList = lists:keyreplace(Mode, 1, ModeList, {Mode, NewChapterList}),
    MaxDunId = lists:max(dungeon_data:list({Mode, ChapterId})),
    Role1 = role_timer:del({dungeon_make_timer,OldDunId}, Role),
    NRole = Role1#role{m_dungeon = MDungeon#m_dungeon{list = NewModeList, dun_id = MaxDunId, max_dun_id = MaxDunId}},
    push_ext_reward(NRole),
    push(NRole),
    push_item_speed(NRole),
    {ok, set_hook_timer(NRole)};
gm(Role = #role{m_dungeon = MDungeon = #m_dungeon{list = ModeList, mode = Mode, chapter_id = ChapterId, dun_id = OldDunId}}, {open_to, MaxDunId}) ->
    case MaxDunId >= OldDunId of
        true ->
            ChapterList = list_util:keyfind(Mode, ModeList, []),
            DunList = [#dungeon{id = DunId, status = ?dun_status_finish} || DunId <- dungeon_data:list({Mode,ChapterId}), MaxDunId >= DunId],
            Chapter = #dun_chapter{id = ChapterId, status = ?true, list = DunList},
            NewChapterList = lists:keyreplace(ChapterId, #dun_chapter.id, ChapterList, Chapter),
            NewModeList = lists:keyreplace(Mode, 1, ModeList, {Mode, NewChapterList}),
            NewMaxDunId = lists:max([DunId || DunId <- dungeon_data:list({Mode, ChapterId}), MaxDunId >= DunId]),
            Role1 = role_timer:del({dungeon_make_timer,OldDunId}, Role),
            Role2 = Role1#role{m_dungeon = MDungeon#m_dungeon{list = NewModeList, dun_id = NewMaxDunId, max_dun_id = NewMaxDunId}},
            QuestRole = quest:accept_dungeon(Role2, MaxDunId),
            NRole = feat:accept_dungeon(QuestRole, MaxDunId),
            push_ext_reward(NRole),
            push(NRole),
            push_item_speed(NRole),
            {ok, set_hook_timer(NRole)};
        _ -> 
            ok 
    end;
gm(Role = #role{m_dungeon = MDungeon = #m_dungeon{dun_id = DunId}}, {next}) ->
    case get_dun(Role, DunId) of 
        {ok, Dun = #dungeon{}} ->
            Role1 = replace_dun(Role#role{m_dungeon = MDungeon#m_dungeon{max_dun_id = DunId}}, Dun#dungeon{status = ?dun_status_finish, cool_time = 0}),
            NRole = role_timer:del({dungeon_make_timer,DunId}, Role1),
            push_now(NRole),
            push_item_speed(NRole),
            {ok, auto_make_next(NRole, ?false)};
        _ ->
            ok 
    end;
gm(Role = #role{m_dungeon = #m_dungeon{dun_id = DunId}}, {skip_cool_time}) ->
    case get_dun(Role, DunId) of 
        {ok, Dun = #dungeon{status = ?dun_status_makeing}} ->
            Role1 = replace_dun(Role, Dun#dungeon{status = ?dun_status_combat, cool_time = 0}),
            NRole = role_timer:del({dungeon_make_timer,DunId}, Role1),
            push_now(NRole),
            {ok, NRole};
        _ ->
            ok 
    end;
gm(Role = #role{m_dungeon = MDungeon = #m_dungeon{max_dun_id = MaxDunId}}, {set_hook_time, Time}) ->
    Num = Time div 60,
    {VipRio, HonorRio} = get_rio(Role),
    AddRio = HonorRio + VipRio,
%%    RandCount = get_rand_count(Num, AddRio, 0),
    AllItems = gen_hook_reward(Role, MaxDunId, AddRio, Num, Num, skip, 0),
    NRole = Role#role{m_dungeon = MDungeon#m_dungeon{acc_hook_time = Time, acc_hook_items = AllItems}},
    push_hook(NRole),
    {ok, NRole}.

%% @doc 制作关卡
-spec make(#role{}) -> {ok, #role{}} | {false, binary()}.
make(Role = #role{m_dungeon = MDungeon = #m_dungeon{dun_id = 0, list = []}, lev = Lev}) ->
    DunId = ?dun_first_id,
    DunData = #dungeon_data{chapter_id = ChapterId, name = DunName} = dungeon_data:get(DunId),
    {Role1, Dun} = do_make(Role, DunData),
    NRole = Role1#role{m_dungeon = MDungeon#m_dungeon{mode = ?dun_mode_normal, chapter_id = ChapterId, dun_id = DunId, list = [{?dun_mode_normal, [#dun_chapter{id = ChapterId, list = [Dun]}]}]}},
    push(NRole),
    {ok, NRole};
make(Role = #role{lev = Lev, m_dungeon = MDungeon = #m_dungeon{mode = Mode, chapter_id = ChapterId, dun_id = DunId, list = ModeList}}) ->
    ChapterList = list_util:keyfind(Mode, ModeList, []),
    Chapter = #dun_chapter{list = DunList} = lists:keyfind(ChapterId, #dun_chapter.id, ChapterList),
    case lists:keyfind(DunId, #dungeon.id, DunList) of 
        #dungeon{status = ?dun_status_finish} ->
            #dungeon_data{next_id = NextId} = dungeon_data:get(DunId),
            case dungeon_data:get(NextId) of 
                DunData = #dungeon_data{name = DunName, chapter_id = ChapterId} -> %% 同一章节
                    {Role1, NewDun} = do_make(Role, DunData),
                    NewChapter = Chapter#dun_chapter{list = [NewDun | DunList]},
                    NewChapterList = lists:keyreplace(ChapterId, #dun_chapter.id, ChapterList, NewChapter),
                    NewModeList = lists:keyreplace(Mode, 1, ModeList, {Mode, NewChapterList}),
                    NRole = Role1#role{m_dungeon = MDungeon#m_dungeon{dun_id = NextId, list = NewModeList}},
                    push_now(NRole),
                    {ok, NRole};
                DunData = #dungeon_data{name = DunName, chapter_id = NewChapterId} -> %% 下一章节
                    {Role1, NewDun} = do_make(Role, DunData),
                    NewChapter = #dun_chapter{id = NewChapterId, list = [NewDun]},
                    NewChapterList = [NewChapter | ChapterList],
                    NewModeList = lists:keyreplace(Mode, 1, ModeList, {Mode, NewChapterList}),
                    NRole = Role1#role{m_dungeon = MDungeon#m_dungeon{chapter_id = NewChapterId, dun_id = NextId, list = NewModeList}},
                    push(NRole),
                    sys_conn:pack_send(13010, {NextId, NewChapterId}),
                    {ok, NRole};
                _ ->
                    {false, ?T("查找不到下一关卡信息")}
            end;
        _ ->
            {false, ?T("当前关卡未通关")}
    end.
do_make(Role, #dungeon_data{id = DunId, time = 0}) ->
    role:apply(async, self(), {?MODULE, auto_combat, []}),
    {Role, #dungeon{id = DunId, status = ?dun_status_combat}};
do_make(Role, #dungeon_data{id = DunId, time = CoolTime}) ->
    ?DEBUG("~ts====>~w time_start ==~w", [Role#role.name, DunId, CoolTime]),
    NRole = role_timer:set(#timer{id = {dungeon_make_timer,DunId}, timeout = max(1, CoolTime*1000), m = ?MODULE, f = apply_make, a = [DunId]}, Role),
    {NRole, #dungeon{id = DunId, status = ?dun_status_makeing, cool_time = date:unixtime() + CoolTime}}.

%% @doc 制作结束
-spec apply_make(#role{}, DunId::pos_integer()) -> {ok, #role{}}.
apply_make(Role, DunId) ->
    role:apply(async, self(), {?MODULE, auto_combat, []}),
    ?DEBUG("~ts====>~w time_end", [Role#role.name, DunId]),
    {ok, Dun} = get_dun(Role, DunId),
    NewDun = Dun#dungeon{status = ?dun_status_combat, cool_time = 0},
    NRole = role_trigger:fire(#evt_dungeon_make{dun_id = DunId}, replace_dun(Role, NewDun)),
    push_now(NRole),
    {ok, NRole}.

%% @doc 自动下一关战斗
-spec auto_combat(#role{}) -> ok | {ok, #role{}}.
auto_combat(Role = #role{lev = Lev, p_eqm = #package{free_cell = FreeCell}, m_dungeon = #m_dungeon{dun_id = DunId}, m_drama = #m_drama{play_list = [], guide_list = []}, misc = Misc = #role_misc{dun_auto_num = Num, dun_auto_lose = LoseNum}}) when Num > 0 andalso LoseNum < 3 ->
    #dungeon_data{lev_limit = LevLimit} = dungeon_data:get(DunId),
    case FreeCell of 
        _ when Lev < LevLimit ->
            notice:alert(util:fbin(?T("需要达到~ts级才能进入下一关"), [color:format({green, LevLimit})])),
            NRole = Role#role{misc = Misc#role_misc{dun_auto_num = 0}},
            push_base(NRole),
            {ok, NRole};
        [_ | _] ->
            {ok, CombatRole} = role_convert:do(combat_role, Role),
            case do_combat(Role, [CombatRole#combat_role{watching = ?false, auto_watch_model = ?COMBAT_AUTO_WATCH_MODEL_IN_UI, is_offline = true, conn_pid = 0}]) of 
                {ok, NRole} ->
                    {ok, NRole#role{misc = Misc#role_misc{dun_auto_num = Num - 1}}};
                _Err ->
                    ?DEBUG("~ts自动发起战斗失败:~w", [Role#role.name, _Err]),
                    NRole = Role#role{misc = Misc#role_misc{dun_auto_num = 0}},
                    push_base(NRole),
                    {ok, NRole}
            end;
        _ ->
            notice:open_bag_full(Role),
            NRole = Role#role{misc = Misc#role_misc{dun_auto_num = 0}},
            push_base(NRole),
            {ok, NRole}
    end;
auto_combat(Role = #role{m_drama = #m_drama{play_list = PlayList, guide_list = GuideList}, misc = Misc = #role_misc{dun_auto_num = DunAuto}}) when DunAuto > 0->
    case PlayList =/= [] orelse GuideList =/= [] of
        true -> notice:alert(?T("触发了剧情引导，停止自动推图"));
        _ -> pass 
    end,
    NRole = Role#role{misc = Misc#role_misc{dun_auto_num = 0}},
    push_base(NRole),
    {ok, NRole};
auto_combat(_Role) ->
    ok.

%% @doc 挑战关卡
-spec combat(#role{}, pos_integer()) -> {ok, #role{}} | {false, binary()}.
combat(Role, 0) ->
    do_combat(Role, []);
combat(Role = #role{m_dungeon = MDungeon = #m_dungeon{max_dun_id = MaxDunId, mode = Mode, chapter_id = ChapterId, dun_id = DunId, list = ModeList}, misc = Misc = #role_misc{dun_auto_num = Auto}, lev = Lev}, _) ->
    {AutoNum, AutoId} = 
    case Auto =:= 0 andalso MaxDunId >= dungeon_data:get_const(auto_combat_dun_id) andalso Lev >= dungeon_data:get_const(auto_combat_lev) of 
        true -> {dungeon_data:get_const(auto_combat_num), MaxDunId};
        false -> {0, 0}
    end,
    NRole = Role#role{m_dungeon = MDungeon#m_dungeon{auto_combat_num = 0, auto_combat_id = AutoId, auto_combat_items = []}, misc = Misc#role_misc{dun_auto_num = AutoNum, dun_auto_lose = 0}},
    case combat_lib:in_type_combat(NRole, ?COMBAT_TYPE_CHAPTER) of 
        true -> 
            push_base(NRole),
            {ok, NRole};
        _ ->
            {Mode, ChapterList} = lists:keyfind(Mode, 1, ModeList),
            #dun_chapter{list = DunList} = lists:keyfind(ChapterId, #dun_chapter.id, ChapterList),
            case lists:keyfind(DunId, #dungeon.id, DunList) of 
                #dungeon{status = ?dun_status_makeing} ->
                    push_base(NRole),
                    {ok, NRole};
                _ ->
                    do_combat(NRole, [])
            end
    end.
do_combat(Role = #role{lev = Lev, m_dungeon = #m_dungeon{mode = Mode, chapter_id = ChapterId, dun_id = DunId, list = ModeList}, power = Power}, CombatRoles) ->
    {Mode, ChapterList} = lists:keyfind(Mode, 1, ModeList),
    #dun_chapter{list = DunList} = lists:keyfind(ChapterId, #dun_chapter.id, ChapterList),
    case lists:keyfind(DunId, #dungeon.id, DunList) of 
        #dungeon{status = ?dun_status_combat} ->
            #dungeon_data{name = DunName, unit_id = UnitId, power = DefPower, lev_limit = LevLimit} = dungeon_data:get(DunId),
            case Lev >= LevLimit of
                true ->
                    Args = #{on_role_combat_end => {?MODULE, combat_over, [{DunId, date:unixtime()}]}, ext_args => [{cli_ext_args, [DunId]}, {save_replay, true}], attack_power => Power, defend_power => DefPower, combat_role => CombatRoles},
                    case combat_lib:start_mon_combat(Role, ?COMBAT_TYPE_CHAPTER, UnitId, Args) of
                        {false, Reason} ->
                            {false, Reason};
                        {ok, _ComPid} ->
                            NewRole = role_trigger:fire(#evt_dungeon_enter{count = 1}, Role),
                            push_base(NewRole),
                            log:save(task, {NewRole, 0, DunId, DunName, 98, ?LS("副本"), util:fbin("lev:~w，power: ~w", [Lev, Power])}),
                            {ok, NewRole}
                    end;
                _ ->
                    {false, util:fbin(?T("需要达到~ts级才能进入下一关"), [color:format({green, LevLimit})])}
            end;
        _ ->
            {false, ?T("当前状态不能挑战")}
    end.

%% @doc 战斗结束处理
-spec combat_over(#role{}, #combat_result{}, #combat{}, tuple()) -> {ok, #role{}, list()}.
combat_over(Role = #role{id = RoleId, misc = Misc, lev = Lev, power = Power, m_dungeon = MDungeon = #m_dungeon{list = ModeList, auto_combat_id = AutoId, auto_combat_num = AutoNum, auto_combat_items = AutoItems}, assets = #assets{exp = Exp}},
    #combat_result{result = ?COMBAT_RESULT_WIN, a_stat_info = AStat, replay_id = ReplayId, hurt_statistics = HurtStatistics}, Combat = #combat{target_role_name = TargetName}, {DunId, StartTime}) ->
    #dungeon_data{name = DunName, chapter_id = ChapterId, mode = Mode, next_id = NextId, items = BaseItems, drop_ids = DropIds, energy_max = NewEnergyMax} = dungeon_data:get(DunId),
    {Mode, ChapterList} = lists:keyfind(Mode, 1, ModeList),
    Chapter = #dun_chapter{list = DunList} = lists:keyfind(ChapterId, #dun_chapter.id, ChapterList),
    Dun = #dungeon{} = lists:keyfind(DunId, #dungeon.id, DunList),
    NewDun = Dun#dungeon{status = ?dun_status_finish},
    NewDunList = lists:keyreplace(DunId, #dungeon.id, DunList, NewDun),
    ChapterStatus = case dungeon_data:get(NextId) of 
        #dungeon_data{chapter_id = ChapterId} -> ?false;
        _ -> ?true 
    end,
    {OtherDrops, _} = get_other_drop_id(Role),
    ReturnDrops = get_return_drop_id(Role),
    DropBaseItems = base_drop(Role, 1, DropIds ++ OtherDrops ++ ReturnDrops, []),
    NewChapter = Chapter#dun_chapter{list = NewDunList, status = ChapterStatus},
    NewChapterList = lists:keyreplace(ChapterId, #dun_chapter.id, ChapterList, NewChapter),
    NewModeList = lists:keyreplace(Mode, 1, ModeList, {Mode, NewChapterList}),
    AllItems = item_lib:merge(DropBaseItems, BaseItems),
    {ok, Role0 = #role{lev = NewLev, assets = Assets = #assets{exp = NewExp}}, RewardItems} = drop_lib:gain_combat_drop(Role, Combat, ?COMBAT_RESULT_WIN, AllItems, ?log_dungeon, util:fbin("副本dun_id=~w", [DunId])),
    {NewAutoNum, NewAutoItems} = case AutoId > 0 of  
        true -> 
            {AutoNum + 1, item_lib:merge([{element(1,I), element(3,I)} || I <- RewardItems], AutoItems)};
        _ -> 
            {AutoNum, AutoItems}
    end,
%%    ChapterAwards = list_util:keyfind(ChapterId, AllAwards, []),
%%    {NewChapterAwards1, PushList1} = case dungeon_data:get_awards_by_dun_id(DunId) of
%%        AwardId when AwardId >0 ->
%%            case lists:keyfind(AwardId, 1, ChapterAwards) of
%%                {_, ?dun_chapter_award_finish} -> {ChapterAwards, []};
%%                _ ->
%%                    NewData  = lists:keystore(AwardId, 1, ChapterAwards, {AwardId, ?dun_chapter_award_award}),
%%                    {NewData, [{ChapterId, NewData}]}
%%            end;
%%        _ -> {ChapterAwards, []}
%%    end,
%%    AddAward = case dungeon_data:get(NextId) of
%%        #dungeon_data{chapter_id = ChapterId2} when ChapterId2 =/= ChapterId ->
%%            Add = [{Id, 0} || {Id, _} <- dungeon_data:get_awards_by_chapter(ChapterId2)],
%%            [{ChapterId2, Add}];
%%        _ -> []
%%    end,
%%    PushList = PushList1 ++ AddAward,
%%    case PushList of
%%        [] -> ok;
%%        _ -> sys_conn:pack_send(13013, {PushList})
%%    end,
%%    notice_msg(Role, DunId),
%%    NewChapterAwards = AddAward ++ lists:keystore(ChapterId, 1, AllAwards, {ChapterId, NewChapterAwards1}),
    Role1 = Role0#role{m_dungeon = MDungeon#m_dungeon{chapter_awrads = [], list = NewModeList, max_dun_id = DunId, auto_combat_num = NewAutoNum, auto_combat_items = NewAutoItems, is_first = ?true}, assets = Assets#assets{energy_max = NewEnergyMax}, misc = Misc#role_misc{dun_auto_lose = 0}},
    Role3 = case DunId =:= ?dun_first_id of 
        true -> set_hook_timer(Role1);
        _ -> Role1 
    end,
    Time = date:unixtime() - StartTime,
    do_ref_replay(Role3, ReplayId, DunId, Time),
    ?DEBUG("drop===~w===>~w, dun_id:~w status:~w, exp = ~w, items = ~w", [AllItems, RewardItems, DunId, ChapterStatus, NewExp, RewardItems]),
    push_now(Role3),
    push_item_speed(Role3),
    AutoRole = auto_make_next(Role3, ChapterStatus),
    QuestRole = quest:accept_dungeon(AutoRole, DunId),
    NRole = feat:accept_dungeon(QuestRole, DunId),
    rank_listener:handle(dungeon, NRole, 1),
    convert:push_ext_rate(NRole),
    ?DEBUG("=========+~w", [AStat]),
    {MvpBid, MvpHurt, TotalHurt} = calc_mvp(AStat, 0, 0, 0),
    %% sys_conn:pack_send(20006, {?COMBAT_RESULT_WIN, combat_end:gen_cli_items(RewardItems, []), ?true, 0, 0, ?COMBAT_TYPE_CHAPTER}),
    UseSkin = partner_skin:get_use_skin_by_bid(NRole, MvpBid),
    sys_conn:pack_send(13016, {?COMBAT_RESULT_WIN, combat_end:gen_cli_items(RewardItems, []), ?COMBAT_TYPE_CHAPTER, MvpBid, MvpHurt, TotalHurt, Lev, Exp, NewLev, NewExp, NewAutoNum, TargetName, HurtStatistics, UseSkin}),
    RecruitRole = recruit:fire(NRole),
    HallowsRole = hallows:pass_dun(RecruitRole),
    WareRole = case ChapterStatus of
                   ?true ->
                       gift_trigger:fire(HallowsRole, main_chapter_pass, [{?dungeon_pass_chapter, ChapterId}]);
                   _ ->
                       HallowsRole
               end,
    NewRole = role_trigger:fire(#evt_dungeon_pass{dungeon_id = DunId}, WareRole),
    star_tower:fire(NewRole, #evt_dungeon_pass{dungeon_id = DunId}),
    log:save(join, {NewRole, ?LS("功能玩法"), ?LS("剧情副本")}),
    log:save(task, {NewRole, 1, DunId, DunName, 98, ?LS("副本"), util:fbin("lev:~w，power: ~w", [Lev, Power])}),

    ets:insert(dungeon_info, {RoleId, DunId}),

    push_ext_reward(NewRole),
    NewRole2 = welfare:fire(NewRole),
    {ok, NewRole2, #{is_show_panel => 2}};
combat_over(Role = #role{lev = Lev, power = Power, misc = Misc = #role_misc{is_do_online = ?true, dun_auto_num = DunAuto}, m_dungeon = MDungeon}, _CombatResult, _Combat, {DunId, _}) when DunAuto > 0 ->
    notice:alert(?T("战斗失败，停止自动推图")),
    NRole = Role#role{misc = Misc#role_misc{dun_auto_num = 0}, m_dungeon = MDungeon#m_dungeon{is_first = ?false}},
    #dungeon_data{name = DunName} = dungeon_data:get(DunId),
    log:save(task, {NRole, 2, DunId, DunName, 98, ?LS("副本"), util:fbin("lev:~w，power: ~w", [Lev, Power])}),
    push_base(NRole),
    push_now(NRole),
    {ok, NRole};
combat_over(Role = #role{lev = Lev, power = Power, misc = Misc = #role_misc{dun_auto_lose = Lose}, m_dungeon = MDungeon}, _CombatResult, _Combat, {DunId, _}) ->
    role:apply(async, self(), {1000, 1200, ?MODULE, auto_combat, []}),
    NRole = Role#role{misc = Misc#role_misc{dun_auto_lose = Lose + 1}, m_dungeon = MDungeon#m_dungeon{is_first = ?false}},
    #dungeon_data{name = DunName} = dungeon_data:get(DunId),
    log:save(task, {NRole, 2, DunId, DunName, 98, ?LS("副本"), util:fbin("lev:~w，power: ~w", [Lev, Power])}),
    push_now(NRole),
    {ok, NRole}.
base_drop(Role, N, DropIds, Items) when N > 0 ->
    Items1 = 
    case drop_lib:common_drop(Role, DropIds) of
        [{_, DropItems, _, _}] -> [{Bid,Val} || {Bid,_,Val} <- DropItems];
        _ -> []
    end,
    base_drop(Role, N - 1, DropIds, item_lib:merge(Items1, Items));
base_drop(_Role, _N, _DropIds, Items) ->
    Items.

%% 计算mvp伙伴
calc_mvp([], TotalHurt, MvpHurt, MvpBid) ->
    {MvpBid, MvpHurt, TotalHurt};
calc_mvp([#{object_bid := Bid, hurt := Hurt} | T], TotalHurt, MvpHurt, MvpBid) ->
    case Hurt > MvpHurt of 
        true ->
            calc_mvp(T, TotalHurt + Hurt, Hurt, Bid);
        _ ->
            calc_mvp(T, TotalHurt + Hurt, MvpHurt, MvpBid)
    end.

%% @doc 自动制作下一关卡
auto_make_next(Role = #role{misc = #role_misc{dun_auto_num = AutoNum}}, Flag) when AutoNum > 0 orelse Flag =:= ?false ->
    case make(Role) of 
        {ok, NRole} -> NRole;
        _ -> Role 
    end;
auto_make_next(Role, _) ->
    Role.

%% @doc 公告处理
notice_msg(Role = #role{lev = Lev}, DunId) ->
    NFun = fun(#{group_id := GroupId}) ->
        case recruit_data:get_group(GroupId) of
            #{name := Name} ->
                #dungeon_data{name = DunName} = dungeon_data:get(DunId),
                notice:broadcast(rumor_left_top, color:msg(?T("冒险者~ts高歌猛进，顺利通关关卡~ts，开启~ts，可以召唤更高资质的强力英雄啦，实力即将起飞！"), [Role, {blue, DunName}, {blue, Name}]));
            _ -> ok
        end;
        (_) -> ok
    end,
    Fun = fun(Data) ->
            case maps:get(limit_id, Data, []) of
                [] -> ok;
                CondList ->
                    case lists:keyfind(dun, 1, CondList) of
                        {dun, DunId} ->
                            case lists:keyfind(lev, 1, CondList) of
                                false -> NFun(Data);
                                {lev, LimitLev} when Lev >= LimitLev -> NFun(Data);
                                _ -> ok
                            end;
                        _ ->
                            ok
                    end
            end
    end,
    lists:foreach(Fun, recruit_data:dun_list()).

%% 获取额外掉落
get_other_drop_id(Role) ->
    get_other_drop_id(?id_list_other_drop, Role, {[], []}).

get_other_drop_id([], _Role, L) -> L;
get_other_drop_id([Bid | Other], Role, {DropIdL1, DropIdL2}) ->
    Now = date:unixtime() + ?day_s(2),
    case holiday_lib:get_open_holiday(Role, Bid) of
        #holiday{end_time = EndTime, reward = [0, DropId2 | _]} when EndTime >= Now ->
            get_other_drop_id(Other, Role, {DropIdL1, [DropId2 | DropIdL2]});
        #holiday{end_time = EndTime, reward = [DropId1, 0 | _]} when EndTime >= Now ->
            get_other_drop_id(Other, Role, {[DropId1 | DropIdL1], DropIdL2});
        #holiday{end_time = EndTime, reward = [DropId1, DropId2 | _]} when EndTime >= Now ->
            get_other_drop_id(Other, Role, {[DropId1 | DropIdL1], [DropId2 | DropIdL2]});
        _ ->
            get_other_drop_id(Other, Role, {DropIdL1, DropIdL2})
    end.
get_other_drop_items(Role, DropNum, Type) ->
    get_other_drop_items(?id_list_other_drop, Role, DropNum, [], Type).
get_other_drop_items([], _Role, _DropNum, L, _Type) -> L;
get_other_drop_items([Bid | Other], Role, DropNum, L, Type) ->
    Time = date:unixtime(),
    Now = date:unixtime() + ?day_s(2),
    case holiday_lib:get_open_holiday(Role, Bid) of
        #holiday{end_time = EndTime, reward = [_, 0 | _]} when EndTime >= Now ->
            get_other_drop_items(Other, Role, DropNum, L, Type);
        #holiday{camp_id = CampId, end_time = EndTime, reward = [_, DropId2 | _]} when EndTime >= Now ->
            case holiday_mgr:get_holiday_real_open_time(CampId) of
                OpenTime when is_integer(OpenTime) andalso Type =/= fast_combat -> %% 增加判断:快速作战不会被活动开启时间影响
                    DropNum2 = max(60, (Time - OpenTime)) div 60,
                    DropItem = base_drop(Role, list_util:min([DropNum, DropNum2, 1500]), DropId2, []),
                    get_other_drop_items(Other, Role, DropNum, item_lib:merge(DropItem, L), Type);
                _ ->
                    DropItem = base_drop(Role, min(DropNum, 1500), DropId2, []),
                    ?DEBUG("活动~w 掉落次数~w,掉落~w", [Bid, min(DropNum, 1500), DropItem]),
                    get_other_drop_items(Other, Role, DropNum, item_lib:merge(DropItem, L), Type)
            end;
        _ ->
            get_other_drop_items(Other, Role, DropNum, L, Type)
    end.

%% 获得回归掉落
get_return_drop_id(Role) ->
    case holiday_return:check_open(Role) of
        {ok, _} -> [?holiday_return_drop_pass];
        _ -> []
    end.
get_return_drop_items(Role = #role{m_holiday_return = #m_holiday_return{end_time = EndTime}}, DropNum) ->
    Now = date:unixtime(),
    case holiday_return:check_open(Role) of
        {ok, _} when EndTime >= Now  ->
            DropItem = base_drop(Role, list_util:min([DropNum, 1500]), ?holiday_return_drop_hook, []),
            DropItem;
        _ ->
            []
    end.

%% @doc 挂机奖励
gen_hook_reward(Role = #role{lev = Lev}, DunId, AddBaseRatio, BaseNum, DropNum, Type, NowHookEnergy) ->
    #dungeon_data{hook_items = HookItems0, hook_drop_ids = HookDropIds, hook_lev_add = LevAdd} = dungeon_data:get(DunId),
    LevItems = case [I || {NeedLev, I} <- LevAdd, Lev >= NeedLev] of
        [I | _] -> I;
        _ -> []
    end,
    HookItems1 = item_lib:merge(HookItems0, LevItems),
    RioItems = dungeon_data:get_const(vip_reward),
    Fun = fun({Bid, Val}, Acc) ->
              case lists:member(Bid, RioItems) of
                  true -> [{Bid, round(Val * BaseNum * (1000 + AddBaseRatio) / 1000)} | Acc];
                  _ -> [{Bid, round(Val * BaseNum)}|Acc]
              end
          end,
    HookItems = lists:foldl(Fun, [], HookItems1),
    DropItem1 = get_other_drop_items(Role, DropNum, Type),
    ?DEBUG("活动额外掉落~w", [DropItem1]),
    DropItem2 = get_return_drop_items(Role, DropNum),
    DropItems3 = item_lib:merge(DropItem1, base_drop(Role, min(1500,DropNum), HookDropIds, [])),
    DropItems = item_lib:merge(DropItem2, DropItems3),
    check_energy_max(Role, item_lib:merge(DropItems, HookItems), NowHookEnergy).

%% @doc 快速战斗
-spec fast_combat(#role{}) -> {ok, #role{}} | {false, binary()}.
fast_combat(#role{m_dungeon = #m_dungeon{max_dun_id = 0}}) ->
    {false, ?T("请先通关第一个关卡")};
fast_combat(Role = #role{lev = OldLev, m_dungeon = MDungeon = #m_dungeon{max_dun_id = MaxDunId, fast_combat_add_time = FastCombatAddTime}, m_vip = #m_vip{lev = VipLev}, assets = #assets{exp = OldExp}}) ->
    N = var:get_var(Role, day, ?var_day_dungeon_fast_combat),
    FreeN = var:get_var(Role, day, ?var_day_dungeon_fast_combat_free),
    PN = var:get_var(Role, day, ?var_day_dungeon_fast_combat_by_privilege),
    HdN = var:get_var(Role, day, ?var_day_dungeon_fast_combat_by_holiday),
    FirstN = var:get_var(Role, other, ?var_other_first_fast_combat),
    IsPrivilege = privilege:is_effect(Role, ?privilege_fast_combat),
    HdFreeNum = util:if_true(is_open_holiday(Role) =:= 1, dungeon_data:get_const(hd_fast_combat_free_time), 0),
    FreeNum = dungeon_data:get_const(quick_swap_free_times) + util:if_true(IsPrivilege, ?privilege_fast_combat_free_num, 0) + HdFreeNum,
    LossRet =
    case FirstN =:= 0 of
        true ->
            {ok, var:set_var(Role, other, ?var_other_first_fast_combat, 1)};
        _ ->
            case FreeN < FreeNum of
                true -> %% 还有免费次数 优先使用
                    RoleT = var:set_var(Role, day, ?var_day_dungeon_fast_combat_free, FreeN + 1),
                    {ok, RoleT};
                _ ->
                    case role_gain:do(Role, format:val_to_loss([{dungeon_data:get_const(quick_swap_item),1}], fast_combat)) of
                        {ok, Role0} -> %% 道具充足 优先使用
                            {ok, Role0};
                        _ ->
                            P_max = privilege_data:fast_combat_max(),
                            P_loss = privilege_data:fast_combat(PN + 1),
                            Hd_max = dungeon_data:get_const(hd_fast_combat_buy_time),
                            Hd_loss = dungeon_data:get_const(hd_fast_combat_lose),
                            IsHoliday = is_open_holiday(Role),
                            case dungeon_data:fast_combat_num(N + 1) of
                                {VipLevLimit, Const} when VipLev >= VipLevLimit -> %% VIP等级满足购买条件
                                    Role0 = var:set_var(Role, day, ?var_day_dungeon_fast_combat, N + 1),
                                    role_gain:do(Role0, [#loss{label = gold, val = Const}]);
                                _ when IsHoliday =:= 1 andalso Hd_max > HdN ->
                                    Role0 = var:set_var(Role, day, ?var_day_dungeon_fast_combat_by_holiday, HdN + 1),
                                    HDLoss = format:val_to_loss(Hd_loss, fast_combat_by_holiday),
                                    role_gain:do(Role0, HDLoss);
                                _ when IsPrivilege andalso P_max > PN ->
                                    Role0 = var:set_var(Role, day, ?var_day_dungeon_fast_combat_by_privilege, PN + 1),
                                    role_gain:do(Role0, [#loss{label = gold, val = P_loss}]);
                                {NeedVipLev, _} ->
                                    {false, util:fbin(?T("提升到VIP~w可增加次数"), [NeedVipLev])};
                                _ ->
                                    {false, ?T("今天快速战斗次数已用完")}
                            end
                    end
            end
    end,
    case LossRet of
        {ok, Role1} ->
            DropNum = dungeon_data:get_const(quick_swap_reward) + FastCombatAddTime,
%%            case VipLev > 0 of
%%                true ->
%%                    dungeon_data:get_const(vip_quick_swap) + FastCombatAddTime;
%%                _ ->
%%                    dungeon_data:get_const(quick_swap_reward) + FastCombatAddTime
%%            end,
            ShowDropNum = dungeon_data:get_const(quick_swap_reward) + FastCombatAddTime,
            BaseNum = DropNum,
            {VipRio, HonorRio} = get_rio(Role),
            AddRio = HonorRio + VipRio,
%%            RandCount = get_rand_count(BaseNum, AddRio, 0),
            AllItems = gen_hook_reward(Role, MaxDunId, AddRio, BaseNum, DropNum, fast_combat, 0),
            ?DEBUG("============~w dropnum:~w=== ~w", [MaxDunId, DropNum, AllItems]),
            GL = format:val_to_gain(AllItems, dun_fast_combat),
            case role_gain:do(Role1, GL, #gain_loss_opts{is_continue = false}) of 
                {ok, Role2 = #role{lev = NewLev, assets = #assets{exp = NewExp}}, _GainOpts} ->
                    Role2T = var:add_var(Role2, day, ?var_day_hd_7002_fast_combat, 1),
                    Role3 = role_trigger:fire(#evt_dungeon_fast_combat{}, Role2T),
                    {ok, Role4} = holiday_lucky_dog_lib:fire(Role3, evt_dungeon_fast_combat, 0),
                    NewFastCombatAddTime = min(FastCombatAddTime + dungeon_data:get_const(fast_combat_add_time), dungeon_data:get_const(fast_combat_add_max_time)),
                    NRole = Role4#role{m_dungeon = MDungeon#m_dungeon{fast_combat_add_time = NewFastCombatAddTime}},
                    CliItem = lists:keysort(1, AllItems),
                    sys_conn:pack_send(13007, {2, MaxDunId, ShowDropNum * 60, OldLev, NewLev, world_lev:recalc_list_exp(Role, CliItem), 0, 0, FastCombatAddTime, NewFastCombatAddTime, OldExp, NewExp, VipRio, HonorRio}),
                    push_base(NRole),
                    NewRole = add_buff(NRole),
                    dungeon:push_buff(NewRole),
                    log:log_gain(GL, Role, NewRole, ?LS("快速战斗"), util:fbin("快速战斗:~w", [MaxDunId])),
                    {ok, NewRole};
                {false, #gain{reason = eqm_bag_full, msg = Msg}} ->
                    notice:open_bag_full(Role),
                    {false, Msg};
                {false, Gain = #gain{msg = Msg}} ->
                    ?INFO("====~w", [Gain]),
                    {false, Msg}
            end;
        {false, #loss{msg = Msg}} ->
            {false, Msg};
        {false, Reason} ->
            {false, Reason}
    end.

%% 最大快速战斗次数
max_fast_combat(Role) ->
    vip_fast_combat_num(0, Role).
vip_fast_combat_num(N, Role = #role{m_vip = #m_vip{lev = VipLev}}) ->
    case dungeon_data:fast_combat_num(N + 1) of
        {NeedVipLev, _} when VipLev >= NeedVipLev -> 
            vip_fast_combat_num(N + 1, Role);
        _ -> N 
    end.

%% @doc 扫荡副本
-spec auto(#role{}, DunId::pos_integer(), Num::pos_integer()) -> {ok, #role{}, pos_integer(), list()} | {false, binary()}.
auto(Role = #role{p_bag = PBag}, DunId, Num) when Num > 0 ->
    AlreadyAutoNum = var:get_var(Role, five, ?var_day_five_dungeon_auto),
    MaxAutoNum = dungeon_data:get_const(swap_time),
%%    EveryMaxAutoNum = dungeon_data:get_const(swap_times_max),
    case MaxAutoNum < (AlreadyAutoNum + Num) of
        true ->
            {false, ?T("今天扫荡次数不足")};
        _ ->
            case get_dun(Role, DunId) of
%%                {ok, #dungeon{auto_num = AutoNum}} when AutoNum >= EveryMaxAutoNum ->
%%                    {false, ?T("本关卡今天扫荡次数已用完")};
                {ok, Dun = #dungeon{status = ?dun_status_finish, auto_num = AutoNum}} ->
%%                    Num1 = min(Num, EveryMaxAutoNum - AutoNum),  %% 可扫荡次数
                    Num1 = Num,
                    %% 免费次数
                    SwapFreeNum = case AlreadyAutoNum >= dungeon_data:get_const(free_swap) of
                                   true ->
                                       0;
                                   _ ->
                                       min(dungeon_data:get_const(free_swap) - AlreadyAutoNum, Num1)
                               end,
                    %% 需要消耗次数
                    SwapLossNum = Num1 - SwapFreeNum,
                    SwapItem = dungeon_data:get_const(swap_item),
                    %% 钻石消耗次数
                    SwapGoldNum = case package:count(by_base_id, SwapItem, PBag) of
                                      {[#item{}], Quantity} ->
                                          util:if_true(Quantity >= SwapLossNum, 0, SwapLossNum - Quantity);
                                      _ ->
                                          SwapLossNum
                                  end,
                    SwapItemNum = SwapLossNum - SwapGoldNum,

                    #dungeon_data{auto_items = BaseItems, drop_ids = DropIds} = dungeon_data:get(DunId),
                    {OtherDrops, _} = get_other_drop_id(Role),
                    ReturnDrops = get_return_drop_id(Role),
                    DropItems = base_drop(Role, Num1, DropIds ++ OtherDrops ++ ReturnDrops, []),
                    BaseItems1 = [{Bid,Val*Num1} || {Bid, Val} <- BaseItems],
                    AllItems = item_lib:merge(DropItems, BaseItems1),
                    GL = format:val_to_gain(AllItems, dun_auto),
                    Loss1 = format:val_to_loss([{SwapItem, SwapItemNum}], dun_auto),
                    Fun = fun(Id, Acc) ->
                        case dungeon_data:auto_loss(Id) of
                            LossL when is_list(LossL) ->
                                LossL ++ Acc;
                            _ ->
                                ?ERR("[~ts]不消耗的钻石的扫荡次数[~w]", [Role#role.name, Id]),
                                Acc
                        end
                    end,
                    GoldLoss =
                    case SwapGoldNum > 0 of
                        true ->
                            AutoGoldId = lists:seq( AlreadyAutoNum + SwapFreeNum + SwapItemNum + 1, AlreadyAutoNum + Num1 ),
                            lists:foldl(Fun, [], AutoGoldId);
                        _ ->
                            []
                    end,
                    Loss2 = format:val_to_loss(GoldLoss, dun_auto),
                    AllGL = Loss1 ++ Loss2 ++ GL,
                    case role_gain:do(Role, AllGL) of
                        {ok, Role1} ->
                            NRole = replace_dun(Role1, Dun#dungeon{auto_num = AutoNum + Num1}),
                            Evts = [#evt_dungeon_enter{count = Num1}, #evt_dungeon_auto{count = Num1}],
                            Role2 = role_trigger:fire(Evts, NRole),
                            NewRole = var:set_var(Role2, five, ?var_day_five_dungeon_auto, AlreadyAutoNum + Num1),
                            push_base(NewRole),
                            log:log_gain(AllGL, Role, NewRole, ?log_dungeon, util:fbin("副本扫荡dunid:~w,num:~w", [DunId, Num])),
                            {ok, NewRole, Num1, world_lev:recalc_list_exp(Role, AllItems)};
                        {false, #loss{msg = Msg}} ->
                            {false, Msg};
                        {false, #gain{msg = Msg}} ->
                            {false, Msg}
                    end;
                {ok, #dungeon{}} ->
                    {false, ?T("关卡未通关")};
                {false, Reason} ->
                    {false, Reason}
            end
    end;
auto(_Role, _DunId, _Num) ->
    {false, ?T("错误参数")}.

%% @doc 获取指定副本信息
-spec get_dun(#role{}, DunId::pos_integer()) -> {ok, #dungeon{}} | {false, binary()}.
get_dun(#role{m_dungeon = #m_dungeon{list = ModeList}}, DunId) ->
    case dungeon_data:get(DunId) of 
        #dungeon_data{mode = Mode, chapter_id = ChapterId} ->
            ChapterList = list_util:keyfind(Mode, ModeList, []),
            #dun_chapter{list = DunList} = list_util:keyfind(ChapterId, #dun_chapter.id, ChapterList, #dun_chapter{}),
            case lists:keyfind(DunId, #dungeon.id, DunList) of 
                Dun = #dungeon{} -> {ok, Dun};
                _ -> {false, ?T("关卡未开启")}
            end;
        _ -> {false, ?T("关卡配置数据不存在")}
    end.
    
%% @doc 副本信息更新
-spec replace_dun(#role{}, #dungeon{}) -> #role{}.
replace_dun(Role = #role{m_dungeon = MDungeon = #m_dungeon{list = ModeList}}, Dun = #dungeon{id = DunId}) ->
    #dungeon_data{mode = Mode, chapter_id = ChapterId} = dungeon_data:get(DunId),
    {Mode, ChapterList} = lists:keyfind(Mode, 1, ModeList),
    Chapter = #dun_chapter{list = DunList} = lists:keyfind(ChapterId, #dun_chapter.id, ChapterList),
    NewDunList = lists:keyreplace(DunId, #dungeon.id, DunList, Dun),
    NewChapter = Chapter#dun_chapter{list = NewDunList},
    NewChapterList = lists:keyreplace(ChapterId, #dun_chapter.id, ChapterList, NewChapter),
    NewModeList = lists:keyreplace(Mode, 1, ModeList, {Mode, NewChapterList}),
    Role#role{m_dungeon = MDungeon#m_dungeon{list = NewModeList}}.

%% @doc 设置挂机定时器
-spec set_hook_timer(#role{}) -> #role{}.
set_hook_timer(Role) ->
    role_timer:set(#timer{id = dungeon_hook_timer, timeout = 60000, times = -1, m = ?MODULE, f = apply_hook_timer}, Role).

do_auth_desc(Role, AllItems) ->
    case sys_env:get(?role_auth_env_adult, undefined) of
        {ok, #role_auth_adult{is_mid_exp = ?true}} ->
            case role_auth:get_desc_exp(Role) of
                Val when Val =< 0 -> [];
                Val ->
                    Fun = fun({Id, Num}, Acc) ->
                        case lists:member(Id, [?assets_gold, ?assets_coin, ?assets_energy, ?assets_hero_exp]) of
                            true ->
                                case round(Num * Val / 1000) of
                                    0 -> Acc;
                                    NewNum -> [{Id, NewNum} | Acc]
                                end;
                            _ ->
                                [{Id, Num} | Acc]
                        end
                    end,
                    lists:foldl(Fun, [], AllItems)
            end;
        _ ->
            AllItems
    end.

%% @doc 定时挂机奖励
apply_hook_timer(Role = #role{m_dungeon = MDungeon = #m_dungeon{max_dun_id = MaxDunId, drop_idx = DropIdx, acc_hook_time = AccHookTime, acc_hook_items = AccHookItems}}) ->
    case min(AccHookTime + 60, get_profit_time_max(Role)) of 
        AccHookTime ->
            {ok, Role};
        NewAccHookTime ->
            NewDropIdx = (DropIdx + 1) rem 10,
            DropNum = 1, %% util:if_true(NewDropIdx =:= 0, 1, 0),
            {VipRio, HonorRio} = get_rio(Role),
            AddRio = HonorRio + VipRio,
            %%    RandCount = get_rand_count(1, AddRio, 0),
            NowHookEnergy = list_util:keyfind(?assets_energy, AccHookItems, 0),
            AllItemsT = gen_hook_reward(Role, MaxDunId, AddRio, 1, DropNum, skip, NowHookEnergy),
            AllItems = do_auth_desc(Role, AllItemsT),
            NewAccHookItems = item_lib:merge(AllItems, AccHookItems),
            %% NewAccHookTime = min(AccHookTime + 60, get_profit_time_max(Role)),
            NRole = Role#role{m_dungeon = MDungeon#m_dungeon{last_hook_time = date:unixtime(), drop_idx = NewDropIdx, acc_hook_time = NewAccHookTime, acc_hook_items = NewAccHookItems}},
            case AccHookTime < dungeon_data:get_const(income_receipt_time) andalso NewAccHookTime >= dungeon_data:get_const(income_receipt_time) of
                true -> sys_conn:pack_send(13019, {});
                _ -> pass 
            end,
            push_hook(NRole),
            %% GL = format:val_to_gain(AllItems, dun_fast_combat),
            %% {ok, NRole, _GainOpts1} = role_gain:do(Role1, GL, #gain_loss_opts{is_continue = true}),
            {ok, NRole} 
    end.

%%get_rand_count(AllCount, _Weight, Num) when AllCount =< 0 ->
%%    Num;
%%get_rand_count(AllCount, Weight, Num) ->
%%    case util:rand_per_mille(Weight) of
%%        true -> get_rand_count(AllCount-1, Weight, Num + 1);
%%        _ -> get_rand_count(AllCount-1, Weight, Num)
%%    end.

get_rio(Role) ->
    VipRio =
        case vip:get_effect(Role, normal) of
            L = [_|_] ->
                list_util:keyfind(dungeon, L, 0);
            _ -> 0
        end,
    {VipRio, honor:get_add_exp(Role)}.

get_profit_time_max(Role) ->
    AddProfitTime =
        case vip:get_effect(Role, normal) of
            L = [_|_] ->
                list_util:keyfind(afktime, L, 0);
            _ -> 0
        end,
    dungeon_data:get_const(profit_time_max) + ?hour_s(AddProfitTime).

%% @doc 领取挂机奖励
-spec get_hook(#role{}) -> {false, binary()} | {ok, #role{}}.
get_hook(#role{m_dungeon = #m_dungeon{acc_hook_items = []}}) ->
    {false, ?T("需要累积一定收益才能领取噢~")};
get_hook(Role = #role{p_eqm = PEqm, lev = OldLev, m_dungeon = MDungeon = #m_dungeon{acc_hook_time = AccHookTime, acc_hook_items = AccHookItems, max_dun_id = MaxDunId}, assets = #assets{exp = OldExp}}) ->
    {VipRio, HonorRio} = get_rio(Role),
    AddRio = HonorRio + VipRio,
    {EqmNum, AllItems} = check_eqm_full(check_energy_max(Role, AccHookItems, 0), package:free(PEqm), 100, []),
    GL = format:item_split_by_overlap(format:val_to_gain(AllItems, gen_hook)),
    case role_gain:do(Role, GL, #gain_loss_opts{is_continue = true}) of
        {false, #gain{msg = Msg}} ->
            {false, Msg};
        {ok, Role1 = #role{lev = NewLev, assets = #assets{exp = NewExp}}, GainOpt = #gain_loss_opts{return_gl = SucGL}} ->
            case EqmNum of 
                100 -> pass;
                _ -> notice:alert(?T("背包空间不足，多余装备已自动熔炼"))
            end,
            NRole = Role1#role{m_dungeon = MDungeon#m_dungeon{acc_hook_items = [], acc_hook_time = 0}},
            log:log_gain(GainOpt, Role, NRole, ?LS("挂机收益"), util:fbin("time:~w, 加成值:~w", [AccHookTime, AddRio])),
            CliItems = format:gain_to_val(SucGL),
            NewCliItem = lists:keysort(1, CliItems),
            sys_conn:pack_send(13007, {1, MaxDunId, AccHookTime, OldLev, NewLev, world_lev:recalc_list_exp(Role, NewCliItem), 0, 0, 0, 0, OldExp, NewExp, VipRio, HonorRio}),
            %% notice:assets(SucGL),
            NewRole = role_trigger:fire([#evt_get_hook_count{}], NRole),
            push_hook(NewRole),
            %% notice:alert(?T("VIP玩家可获得额外5%离线收益")),
            {ok, NewRole}
    end.
check_eqm_full([], _, Max, L) ->
    {Max, lists:reverse(L)};
check_eqm_full([{Bid, Num} | T], PosN, Max, L) ->
    case item_data:get(Bid) of 
        #item_base{gain_type = ?item_gain_type_to_partner_eqm} when PosN > 0 -> %% 背包还有格子
            check_eqm_full(T, PosN - 1, Max, [{Bid, Num} | L]);
        #item_base{gain_type = ?item_gain_type_to_partner_eqm} when Max =:= 0 -> %% 自动转换次数上限
            check_eqm_full(T, PosN, Max, L);
        #item_base{value = [{Bid1, Num1}], gain_type = ?item_gain_type_to_partner_eqm} ->
            check_eqm_full(T, PosN, max(Max - Num, 0), item_lib:merge([{Bid1, Num1 * min(Num, Max)}], L));
        _ ->
            check_eqm_full(T, PosN, Max, [{Bid, Num} | L]) 
    end.

%% @doc 检查能量最大值上限
check_energy_max(#role{assets = #assets{energy = Energy, energy_max = EnergyMax}}, Items0, NowHookEnergy) ->
    Items = [{Bid, V} || {Bid, V} <- Items0, V > 0],
    N = max(0, EnergyMax - Energy - NowHookEnergy),
    case lists:keyfind(?assets_energy, 1, Items) of 
        {Bid, 0} -> lists:keydelete(Bid, 1, Items);
        {Bid, _N1} when N =:= 0 -> lists:keydelete(Bid, 1, Items);
        {Bid, N1} when N1 > N -> lists:keyreplace(Bid, 1, Items, {Bid, N});
        _ -> Items 
    end.

%% @doc 当前已通关最大副本ID
-spec max_dun_id(#role{}) -> pos_integer().
max_dun_id(#role{m_dungeon = #m_dungeon{max_dun_id = MaxDunId}}) -> MaxDunId.

%% @doc 推送通关额外奖励
-spec push_ext_reward(#role{}) -> ok.
push_ext_reward(#role{m_dungeon = #m_dungeon{max_dun_id = _MaxDunId, ext_reward = ExtReward}}) -> 
    %% Data = case dungeon_data:list_ext_reward() -- ExtReward of 
    %%     [Id | _] ->
    %%         #{limit_id := LimitId} = dungeon_data:ext_reward(Id),
    %%         {Id, util:if_true(MaxDunId >= LimitId, ?true, ?false)};
    %%     _ ->
    %%         {0, 0}
    %% end,
    sys_conn:pack_send(13008, {ExtReward}),
    ok.

%% @doc 领取通关额外奖励
-spec get_ext_reward(#role{}, Id::pos_integer()) -> {ok, #role{}} | {false, binary()}.
get_ext_reward(Role = #role{m_dungeon = MDungeon = #m_dungeon{max_dun_id = MaxDunId, ext_reward = ExtReward}}, Id) ->
    case dungeon_data:ext_reward(Id) of 
        #{limit_id := LimitId} when LimitId > MaxDunId ->
            {false, ?T("通关条件未达成")};
        Data = #{items := Items} ->
            case lists:member(Id, ExtReward) of 
                true ->
                    {false, ?T("奖励已领取")};
                false ->
                    GL = format:val_to_gain(Items, dungeon),
                    case role_gain:do_notice(Role, GL) of 
                        {ok, Role1} ->
                            NRole = Role1#role{m_dungeon = MDungeon#m_dungeon{ext_reward = [Id | ExtReward]}},
                            log:log_gain(GL, Role, NRole, ?LS("副本通关奖励"), util:fbin("副本额外奖励id:~w", [Id])),
                            push_ext_reward(NRole),
                            NRole2 = welfare:fire(NRole),
                            Notice = maps:get(notice, Data, <<>>),
                            case Notice of
                                <<>> -> ok;
                                _ ->
                                    try
                                        Msg = util:fbin(Notice, [Role#role.name]),
                                        notice:broadcast(rumor_left_top, Msg)
                                    catch
                                        _ : _ -> ok
                                    end
                            end,
                            {ok, NRole2};
                        {false, #gain{msg = Msg}} ->
                            {false, Msg}
                    end
            end;
        _ ->
            {false, ?T("奖励不存在")}
    end.

%% @doc 关卡是否通关
-spec is_pass(#role{}, DunId :: integer()) -> boolean().
is_pass(#role{m_dungeon = #m_dungeon{list = ModeList}}, DunId) ->
    case dungeon_data:get(DunId) of
        #dungeon_data{mode = Mode, chapter_id = ChapterId} ->
            ChapterList = list_util:keyfind(Mode, ModeList, []),
            case lists:keyfind(ChapterId, #dun_chapter.id, ChapterList) of
                #dun_chapter{list = DunList} ->
                    case lists:keyfind(DunId, #dungeon.id, DunList) of
                        #dungeon{status = ?dun_status_finish} -> true;
                        _ -> false
                    end;
                _ -> false
            end;
        _ -> false
    end.

add_buff(Role = #role{m_dungeon = MDungeon = #m_dungeon{buff_list = BuffList}}) ->
    BuffId = dungeon_data:get_const(quick_buff),
    #buff_data{seconds = Sec} = buff_data:get_buff(BuffId),
    Time = list_util:keyfind(BuffId, BuffList, date:unixtime()),
    NewBuffList = lists:keystore(BuffId, 1, BuffList, {BuffId, Time + Sec}),
    NRole = Role#role{m_dungeon = MDungeon#m_dungeon{buff_list = NewBuffList}},
    set_buff_timer(NRole).

%% @doc 设置buff超时时间
-spec set_buff_timer(#role{}) -> #role{}.
set_buff_timer(Role = #role{m_dungeon = #m_dungeon{buff_list = BuffList = [_ | _]}}) ->
    Timeout = max(1, lists:min([Time || {_BuffId, Time} <- BuffList, Time > 0]) - date:unixtime()),
    role_timer:set(#timer{id = dungoen_buff_timer, m = ?MODULE, f = apply_buff_timeout, timeout = Timeout * 1000}, Role);
set_buff_timer(Role) ->
    Role.

%% @doc BUFF超时处理
-spec apply_buff_timeout(#role{}) -> {ok, #role{}}.
apply_buff_timeout(Role = #role{m_dungeon = MDungeon = #m_dungeon{buff_list = BuffList}}) ->
    Now = date:unixtime(),
    NewBuffList = [{BuffId, Time} || {BuffId, Time} <- BuffList, (Time > Now orelse Time =:= 0)],
    NRole = Role#role{m_dungeon = MDungeon#m_dungeon{buff_list = NewBuffList}},
    push_buff(NRole),
    {ok, set_buff_timer(NRole)}.

%% @doc 获取BUFF属性数据
-spec buff_attr(#role{}) -> [].
buff_attr(#role{m_dungeon = #m_dungeon{buff_list = BuffList}}) ->
    BuffIds = [BuffId || {BuffId, _} <- BuffList],
    role_buff:sum_buff_attr(BuffIds).

%% @doc 推送BUFF信息
-spec push_buff(#role{}) -> ok.
push_buff(#role{m_dungeon = #m_dungeon{buff_list = BuffList}}) ->
    sys_conn:pack_send(13011, {BuffList}),
    ok.

%% 通关记录刷新处理
do_ref_replay(Role, ReplayId, DunId, Time) ->
    ReplayData = to_replay_log(Role),
    dungeon_mgr:ref_repaly(DunId, ReplayData#dungeon_replay_log{repaly_id = ReplayId, time = Time}).
to_replay_log(Role = #role{id = {Rid, Sid}}) ->
    {_, FaceFile, FaceUpdateTime} = role_face:face_info(Role),
    #dungeon_replay_log{
        rid = Rid
        ,sid = Sid
        ,name = Role#role.name
        ,face_id = Role#role.face_id
        ,power = Role#role.power
        ,face_update_time = FaceUpdateTime
        ,face_file = FaceFile
    }.

%% 是否活动期间
is_open_holiday(Role) ->
    case holiday_lib:get_open_holiday(Role, [?hd_7002_rank_fast_combat, ?hd_97002_rank_fast_combat, ?hd_997002_rank_fast_combat]) of
        #holiday{end_time = EndTime} ->
            case EndTime - date:unixtime() - ?day_s > 0 of
                true -> 1;
                _ -> 0
            end;
        _ -> 0
    end.
