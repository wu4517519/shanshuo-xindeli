%%----------------------------------------------------
%% 圣器
%%
%% @author yzq <741287960@qq.com>
%%----------------------------------------------------
-module(hallows).
-export([
    init/0
    ,login_online/0
    ,login_online_both/1
    ,login_online/1
    ,login/1
    ,ready/1
    ,push_base/1
    ,push_base/2
    ,push_pos_base/1
    ,push_quest/1
    ,gm/2
    ,to_cli/2
    ,apply_hallows_timeout/2
    ,apply_hallows_email/2
    ,step_up/3
    ,skill_lev_up/2
    ,use_seal/3
    ,activate/2
    ,rebirth/2
    ,get_hallows/2
    ,calc_all_hallows_attr/1
    ,gm_set_endtime/3
    ,gm_set_step/3
    ,to_rank_power/1
    ,level_up/2
    ,pass_dun/1
    ,update_quest/3
    ,commit_quest/2
]).
-include("common.hrl").
-include("role.hrl").
-include("hallows.hrl").
-include("gain.hrl").
-include("timer.hrl").
-include("package.hrl").
-include("item.hrl").
-include("log.hrl").
-include("formation.hrl").
-include("partner.hrl").
-include("trigger.hrl").
-include("quest.hrl").
-include("assets.hrl").
-include("var.hrl").

%% GM命令 设置过期时间
gm_set_endtime(Role = #role{m_hallows = MHallows = #m_hallows{hallows_list = HallowsList}}, HallowsId, EndTime) ->
    case hallows:get_hallows(Role, HallowsId) of
        false ->
            {false, ?T("圣器未激活")};
        Hallows = #hallows{} ->
            NewHallows = Hallows#hallows{lucky_endtime = date:unixtime() + EndTime},
            NewHallowsList = lists:keystore(HallowsId, #hallows.id, HallowsList, NewHallows),
            Role1 = Role#role{m_hallows = MHallows#m_hallows{hallows_list = NewHallowsList}},
            Role2 = set_hallows_timer(NewHallows, Role1),
            push_base(Role2, HallowsId),
            {ok, Role2}
    end.

%% GM命令 设置圣器阶数
gm_set_step(Role = #role{name = RoleName, m_hallows = MHallows = #m_hallows{hallows_list = HallowsList}}, HallowsId, Step) ->
    NewStep = util:if_true(Step > ?hallows_max_step, ?hallows_max_step, Step),
    case lists:keyfind(HallowsId, #hallows.id, HallowsList) of
        Hallows = #hallows{} ->
            #hallows_data{attr = NewBaseAttr, notice = Notice} = hallows_data:get({HallowsId, NewStep}),
            Hallows1 = Hallows#hallows{step = NewStep, base_attr = NewBaseAttr, lucky = 0, is_notice = 0},
            NewHallows = calc_hallows_attr(Hallows1, Role),
            NewHallowsList = lists:keystore(HallowsId, #hallows.id, HallowsList, NewHallows),
            Role1 = Role#role{m_hallows = MHallows#m_hallows{hallows_list = NewHallowsList}},
            NewRole = del_timer(Role1, HallowsId),
            push_base(NewRole, HallowsId),
            case Notice of
                <<>> -> ok;
                _ ->
                    try
                        Msg = util:fbin(Notice, [RoleName, color:format({href,{?click_type_hallows_step_up, green, [], ?T("【我要进阶】")}})]),
                        notice:broadcast(rumor_left_top, Msg)
                    catch
                        _ : _ -> ok
                    end
            end,
            {ok, NewRole};
        _ ->
            {false, ?T("圣器未激活")}
    end.

%% @doc gm命令
gm(Role, {reset}) ->
    NRole = check_new_quest(Role#role{m_hallows = init()}),
    push_quest(NRole),
    {ok, NRole};
gm(Role = #role{m_hallows = MHallows = #m_hallows{quest_list = QuestList, look_quest_list = LookQuestList}}, {finish_quest, 0}) ->
    NewQuestList = [Q#quest{finish = util:if_true(Finish =:= 2, Finish, ?true)} || Q = #quest{finish = Finish} <- QuestList],
    NewLookQuestList = [Q#quest{finish = util:if_true(Finish =:= 2, Finish, ?true)} || Q = #quest{finish = Finish} <- LookQuestList],
    NRole = Role#role{m_hallows = MHallows#m_hallows{quest_list = NewQuestList, look_quest_list = NewLookQuestList}},
    push_quest(NRole),
    hallows_look:push_quest(NRole),
    {ok, NRole};
gm(Role = #role{m_hallows = MHallows = #m_hallows{hallows_list = HallowsList}}, {skill_lev_up, HallowsId, SkillLev}) ->
    case hallows:get_hallows(Role, HallowsId) of
        _ when SkillLev < 1 ->
            {false, ?T("等级不能小于1")};
        false ->
            {false, ?T("该圣器未激活")};
        Hallows = #hallows{step = Step, skill = Skills, rebirth_loss = RebirthLoss} ->
            case lists:keyfind(1, #hallows_skill.pos, Skills) of
                Skill = #hallows_skill{} ->
                    case SkillLev > ?hallows_max_skill of
                        true ->
                            {false, ?T("技能超过最高值")};
                        _ ->
                            case hallows_data:get_skill({HallowsId, SkillLev - 1}) of
                                {_, LossCfg, StepLimit} ->
                                    case StepLimit > Step of
                                        true ->
                                            {false, util:fbin("圣器需达到~w阶后才能升级", [StepLimit])};
                                        _ ->
                                            {SkillBid, _, _} = hallows_data:get_skill({HallowsId, SkillLev}),
                                            NewSkill = Skill#hallows_skill{skill_bid = SkillBid, lev = SkillLev},
                                            NewSkills = lists:keystore(1, #hallows_skill.pos, Skills, NewSkill),
                                            NewRebirthLoss = calc_rebirth_loss(LossCfg, RebirthLoss),
                                            Hallows1 = Hallows#hallows{skill = NewSkills, rebirth_loss = NewRebirthLoss},
                                            NewHallows = calc_hallows_attr(Hallows1, Role),
                                            NewList = lists:keystore(HallowsId, #hallows.id, HallowsList, NewHallows),
                                            NewMHAllows = MHallows#m_hallows{hallows_list = NewList},
                                            NewRole = Role#role{m_hallows = NewMHAllows},
                                            push_base(NewRole, HallowsId),
                                            {ok, NewRole}
                                    end;
                                _ ->
                                    {false, ?T("圣技暂时无法升级")}
                            end
                    end;
                _ ->
                    {false, ?T("该圣技尚未开启")}
            end
    end;
gm(Role = #role{m_hallows = MHallows = #m_hallows{quest_list = QuestList}}, {finish_quest, Id}) ->
    Q = lists:keyfind(Id, #quest.id, QuestList),
    NewQ = Q#quest{finish = ?true},
    NewQuestList = lists:keyreplace(Id, #quest.id, QuestList, NewQ),
    NRole = Role#role{m_hallows = MHallows#m_hallows{quest_list = NewQuestList}},
    push_quest(NRole, [NewQ]),
    {ok, NRole}.

%% 初始化
-spec init() -> #m_hallows{}.
init() -> #m_hallows{}.

%% 在线玩家任务修正处理
-spec login_online() -> ok.
login_online() ->
    role_group:apply(world, {hallows, login_online_both, []}),
    ok.

%% 同时修正圣器和幻化任务
login_online_both(Role) ->
    {ok, NRole} = login_online(Role),
    hallows_look:login_online(NRole).

%% 在线玩家任务修正处理
-spec login_online(#role{}) -> {ok, #role{}}.
login_online(Role = #role{m_hallows = MHallows = #m_hallows{hallows_list = HallowsList, quest_list = QuestList}}) ->
    NewQuestList = quest_revise:do_list(Role, hallows_quest, QuestList),
    NRole = set_hallows_timer(HallowsList, Role#role{m_hallows = MHallows#m_hallows{quest_list = NewQuestList}}),
    NRole1 = check_new_quest(NRole),
    NRole2 = compensate(NRole1, QuestList),
    NewRole = login_check_activate(NRole2),
    push_quest(NewRole),
    {ok, NewRole}.

%% 登陆处理
-spec login(#role{}) -> {ok, #role{}}.
login(Role = #role{m_hallows = #m_hallows{hallows_list = HallowsList, quest_list = QuestList}}) ->
    QuestList1 = quest_revise:do_list(Role, hallows_quest, QuestList),
    {NewQuestList, Role1 = #role{m_hallows = MHallows}} = quest:load_quest(QuestList1, [], hallows_quest, Role),
    NRole = set_hallows_timer(HallowsList, Role1#role{m_hallows = MHallows#m_hallows{quest_list = NewQuestList}}),
    NRole1 = check_new_quest(NRole),
    NRole2 = compensate(NRole1, QuestList),
    NewRole = login_check_activate(NRole2),
    {ok, NewRole}.

%% @doc 上线处理
ready(Role) ->
    IsFirst = var:get_var(Role, other, ?var_other_is_first_hallows, ?false),
    sys_conn:pack_send(24124, {IsFirst}),
    ok.

%% 推送基础数据
-spec push_base(#role{}) -> ok.
push_base(Role = #role{m_hallows = #m_hallows{hallows_list = HallowsList}}) ->
    PushList = hallows:to_cli(Role, HallowsList),
    sys_conn:pack_send(24100, {PushList}),
    ok.

%% 推送基础数据
-spec push_base(#role{}, pos_integer()) -> ok.
push_base(Role, HallowsId) ->
    Hallows = get_hallows(Role, HallowsId),
    PushList = hallows:to_cli(Role, Hallows),
    sys_conn:pack_send(24107, {PushList}),
    ok.

%% 推送激活数据数据
push_activate(Role, HallowsId) ->
    Hallows = get_hallows(Role, HallowsId),
    PushList = hallows:to_cli(Role, Hallows),
    sys_conn:pack_send(24108, {PushList}),
    ok.

%% @doc 推送任务信息
-spec push_quest(#role{}) -> ok.
push_quest(Role = #role{m_hallows = #m_hallows{quest_list = QuestList}}) ->
    CliList = [to_cli(I) || I = #quest{id = Id} <- QuestList, check_quest_to_cli(Role, Id)],
    sys_conn:pack_send(24120, {CliList}),
    ok.

%% @doc 推送任务信息
-spec push_quest(#role{}, list()) -> ok.
push_quest(_Role, List) ->
    CliList = [to_cli(I) || I <- List],
    sys_conn:pack_send(24121, {CliList}),
    ok.
to_cli(#quest{id = Id, finish = Finish, progress = [#quest_progress{target_val = TarVal, value = Val}]}) ->
    {Id, Finish, TarVal, Val};
to_cli(#quest{id = Id, finish = Finish, progress = []}) ->
    {Id, Finish, 1, 1}.

%% 判断任务是否需要传到客户端 
check_quest_to_cli(Role, Id) ->
    #hallows_quest_data{hid = HId} = hallows_data:get_quest(Id),
    get_hallows(Role, HId) == false.

%% 推送上下阵后圣器显示战力变化
-spec push_pos_base(#role{}) -> ok.
push_pos_base(Role = #role{m_hallows = #m_hallows{hallows_list = List}}) ->
    Fun = fun(#hallows{id = Id}) ->
            push_base(Role, Id),
            ok;
        (_) -> ok
    end,
    lists:map(Fun, List),
    ok.

%% @doc 属性转变为客户端数据
-spec to_cli(#role{}, list()) -> list().
to_cli(_Role, HallowsList) when is_list(HallowsList)->
    [Hallow#hallows{add_attr = to_cli_add_attr(list_util:mix_key_val(BaseAttr, AddAttr)), skill = to_cli_skill(Skills) }|| Hallow = #hallows{ base_attr = BaseAttr, add_attr = AddAttr, skill = Skills} <- HallowsList];
to_cli(_Role, Hallow = #hallows{ base_attr = BaseAttr, add_attr = AddAttr, skill = Skills}) ->
    Hallow#hallows{add_attr = to_cli_add_attr(list_util:mix_key_val(BaseAttr, AddAttr)), skill = to_cli_skill(Skills)}.
%% 统合圣器各属性，用于客户端显示
to_cli_add_attr(AddAttr) ->
    [{attr_data:atom_to_int(K), V}||{K, V} <- AddAttr].
to_cli_skill(Skills) ->
    case Skills of
        [_ | _] ->  [Sk#hallows_skill{skill_bid = 0}  || Sk = #hallows_skill{} <- Skills];
        _ ->
            [#hallows_skill{pos = 1}]
    end.

%% 综合各圣器及共鸣属性及上阵伙伴类型计算总战力（用于排行榜）
-spec to_rank_power(#role{}) ->pos_integer().
to_rank_power(_) -> 0.
%%to_rank_power(Role = #role{m_hallows = #m_hallows{hallows_list = HallowsList}}) ->
%%    HallowsAttr = do_calc_attr(HallowsList, []),
%%    to_cli_power(Role, HallowsAttr).

%% @doc 设置圣器清零时间
-spec set_hallows_timer(#hallows{} | list(), #role{}) -> #role{}.
set_hallows_timer([Hallows | T], Role) ->
    set_hallows_timer(T, set_hallows_timer(Hallows, Role));
set_hallows_timer(#hallows{id = Id, lucky_endtime = EndTime}, Role) when EndTime =/= 0 ->
    Now = date:unixtime(),
    Role1 = role_timer:set(#timer{id = {email_hallows_timer, Id}, m = ?MODULE, f = apply_hallows_email, a = [Id], timeout = max(1, EndTime - Now - ?hour_s(3)) * 1000}, Role),
    role_timer:set(#timer{id = {clear_hallows_timer, Id}, m = ?MODULE, f = apply_hallows_timeout, a = [Id], timeout = max(5, EndTime - Now) * 1000}, Role1);
set_hallows_timer(_Hallows, Role) ->
    Role.

%% @doc 删除定时器
del_timer(Role, HallowsId) ->
    Role1 = role_timer:del({email_hallows_timer, HallowsId}, Role),
    role_timer:del({clear_hallows_timer, HallowsId}, Role1).

%% 进阶
-spec step_up(#role{}, pos_integer(), pos_integer()) -> {ok, #role{}} | {false, bitstring()} | {false, bitstring(), #role{}}.
step_up(Role = #role{name = RoleName, m_hallows = MHallows = #m_hallows{hallows_list = HallowsList}}, HallowsId, _IsAutoBuy) ->
    case lists:keyfind(HallowsId, #hallows.id, HallowsList) of
        Hallows = #hallows{step = Step, lucky = Lucky, lucky_endtime = EndTime, rebirth_loss = RebirthLoss} ->
            case Step >= ?hallows_max_step of
                true ->
                    {false, ?T("圣器已进阶至最大阶")};
                _ ->
                    case hallows_data:get({HallowsId, Step}) of
                        #hallows_data{max_lucky = 0} ->
                            {false, ?T("圣器已进阶至最大阶")};
                        #hallows_data{loss = LossCfg, max_lucky = MaxLucky, clear_limit = ClearLimit, clear_time = ClearTime, name = HName} ->
                            Loss = format:val_to_loss(LossCfg, hallows_stepup),
                            case role_gain:do(Role, Loss, #gain_loss_opts{need_notify_fail_item = true}) of
                                {false, #loss{msg = Msg}} ->
                                    {false, Msg};
                                {ok, NRole, _} ->
                                    SuccessRate =  hallows_data:lucky_rate({Step, Lucky}),
                                    {AddLucky, _} = util:rand_list(hallows_data:lucky_rand(), 2),
                                    case util:rand_per_mille(SuccessRate) orelse Lucky + AddLucky >= MaxLucky of
                                        true ->
                                            #hallows_data{notice = Notice} = hallows_data:get({HallowsId, Step + 1}),
                                            NewRebirthLoss = calc_rebirth_loss(LossCfg, RebirthLoss),
                                            Hallows1 = Hallows#hallows{step = Step + 1, lucky = 0, is_notice = 0, rebirth_loss = NewRebirthLoss},
                                            NewHallows = calc_hallows_attr(Hallows1, Role),
                                            NewHallowsList = lists:keystore(HallowsId, #hallows.id, HallowsList, NewHallows),
                                            Role1 = NRole#role{m_hallows = MHallows#m_hallows{hallows_list = NewHallowsList}},
                                            Role2 = del_timer(Role1, HallowsId),
                                            NewRole = role_trigger:fire([#evt_hallows_step{}, #r_evt_hallows_rank{cache = #{hallows_name => HName, lev => Step + 1}}], Role2),
                                            push_base(NewRole, HallowsId),
                                            case Notice of
                                                <<>> -> ok;
                                                _ ->
                                                    try
                                                        Msg = util:fbin(Notice, [RoleName, color:format({href,{?click_type_hallows_step_up, green, [], ?T("【我要进阶】")}})]),
                                                        notice:broadcast(rumor_left_top, Msg)
                                                    catch
                                                        _ : _ -> ok
                                                    end
                                            end,
                                            log:log_gain(Loss, Role, NewRole, ?log_hallows, util:fbin("圣器进阶成功 Id:~w,阶:~w", [HallowsId, Step+1])),
                                            {ok, NewRole};
                                        _ ->
                                            NewLucky = Lucky + AddLucky,
                                            NewEndTime = case ClearLimit =/= 0 andalso NewLucky < ClearLimit of
                                                             true -> util:if_true(EndTime =:= 0, date:unixtime() + ClearTime, EndTime);
                                                             false -> 0
                                                         end,
                                            NewRebirthLoss = calc_rebirth_loss(LossCfg, RebirthLoss),
                                            Hallows1 = Hallows#hallows{lucky = NewLucky, lucky_endtime = NewEndTime, rebirth_loss = NewRebirthLoss},
                                            NewHallows = calc_hallows_attr(Hallows1, Role),
                                            NewHallowsList = lists:keystore(HallowsId, #hallows.id, HallowsList, NewHallows),
                                            Role1 = NRole#role{m_hallows = MHallows#m_hallows{hallows_list = NewHallowsList}},
                                            NewRole = set_hallows_timer(NewHallows, Role1),
                                            push_base(NewRole, HallowsId),
                                            AddAttrVal = attr_sub(Hallows, NewHallows),
                                            #gain_loss_opts{split_str = SplitStr} = #gain_loss_opts{},
                                            Fun = fun({AttrId, Val}, Acc) ->
                                                Msg = util:fbin(?T("~ts+~w"), [attr_data:attr_atom2name(AttrId), Val]),
                                                case Acc of
                                                    <<>> -> Msg;
                                                    _ -> <<Acc/binary, SplitStr/binary, Msg/binary>>
                                                end
                                            end,
                                            PtnMsg = lists:foldl(Fun, <<>>, AddAttrVal),
                                            log:log_gain(Loss, Role, NewRole, ?log_hallows, util:fbin("圣器进阶失败 Id:~w,阶：~w，新幸运值：~w，结束时间:~w ", [HallowsId, Step, NewLucky, NewEndTime])),
                                            NewRole2 = role_trigger:fire(#evt_hallows_step_intensify{}, NewRole),
                                            {false, color:format({green, PtnMsg}), NewRole2}
                                    end
                            end;
                        _ ->
                            {false, ?T("不存在的圣器")}
                    end
            end;
        _ ->
            {false, ?T("该圣器尚未激活")}
    end.

%% @doc 圣器幸运值清零处理
-spec apply_hallows_timeout(#role{}, pos_integer()) -> {ok, #role{}} | ok.
apply_hallows_timeout(Role = #role{m_hallows = MHallows = #m_hallows{hallows_list = HallowsList}}, HallowsId) ->
    Now = date:unixtime(),
    case lists:keyfind(HallowsId, #hallows.id, HallowsList) of
        Hallows = #hallows{lucky_endtime = EndTime, lucky = Lucky, step = Step} when Now >= EndTime ->
            #hallows_data{clear_limit = ClearLimit} = hallows_data:get({HallowsId, Step}),
            case Step < ?hallows_max_step andalso ClearLimit > Lucky of
                true ->
                    Hallows1 = Hallows#hallows{lucky = 0, lucky_endtime = 0, is_notice = 0},
                    NewHallows = calc_hallows_attr(Hallows1, Role),
                    NewHallowsList = lists:keyreplace(HallowsId, #hallows.id, HallowsList, NewHallows),
                    NRole = Role#role{m_hallows = MHallows#m_hallows{hallows_list = NewHallowsList}},
                    push_base(NRole, HallowsId),
                    {ok, NRole};
                _ -> ok
            end;
        _ ->
            ?ERR("~ts的圣器~w不存在，却执行清零幸运值操作", [Role#role.name, HallowsId]),
            ok
    end.

%% @doc 圣器幸运值清零提前3小时邮件提醒
-spec apply_hallows_email(#role{}, pos_integer()) -> {ok, #role{}} | ok.
apply_hallows_email(Role = #role{id= Rid, m_hallows = MHallows = #m_hallows{hallows_list = HallowsList}}, HallowsId) ->
    Now = date:unixtime(),
    case lists:keyfind(HallowsId, #hallows.id, HallowsList) of
        #hallows{is_notice = 1} ->  %% 已通知的不再通知
            ok;
        Hallows = #hallows{lucky_endtime = EndTime, lucky = Lucky, step = Step} ->
            #hallows_data{clear_limit = ClearLimit, name = Name} = hallows_data:get({HallowsId, Step}),
            case Step < ?hallows_max_step andalso ClearLimit > Lucky andalso (EndTime - Now) =< ?hour_s(3) andalso (EndTime - Now) >= ?minu_s(5) of
                true ->
                    Min = date:diff(minute, EndTime, Now),
                    Hour = Min div 60,
                    Title = ?T("圣器幸运值清零倒计时"),
                    Content =
                        case Hour =:= 0 of
                            true ->
                                color:msg(?T("亲爱的冒险者，您的圣器~ts的幸运值将于~ts分钟后清零，请及时进阶。"),[{red, Name}, {red, Min}]);
                            _ ->
                                color:msg(?T("亲爱的冒险者，您的圣器~ts的幸运值将于~ts小时~ts分钟后清零，请及时进阶。"),[{red, Name}, {red, Hour}, {red, Min - Hour*60}])
                        end,
                    mail:send(Rid, {Title, Content, [], [], ?mail_remark_default}),
                    NewHallows = Hallows#hallows{is_notice = 1},
                    NewHallowsList = lists:keyreplace(HallowsId, #hallows.id, HallowsList, NewHallows),
                    NRole = Role#role{m_hallows = MHallows#m_hallows{hallows_list = NewHallowsList}},
                    {ok, NRole};
                _ -> ok
            end;
        _ ->
            ?ERR("~ts的圣器~w不存在，却发清零幸运值邮件", [Role#role.name, HallowsId]),
            ok
    end.

%% @doc 获取圣器信息
-spec get_hallows(#role{}, pos_integer()) -> #hallows{} | false.
get_hallows(#role{m_hallows = #m_hallows{hallows_list = List}}, HallowsId) ->
    case lists:keyfind(HallowsId, #hallows.id, List) of
        Hallows = #hallows{} ->
            Hallows;
        false -> false
    end;
get_hallows(#role_robot{m_hallows = #m_hallows{hallows_list = List}}, HallowsId) ->
    case lists:keyfind(HallowsId, #hallows.id, List) of
        Hallows = #hallows{} ->
            Hallows;
        false -> false
    end.

%% @doc 圣技升级
-spec skill_lev_up(#role{}, pos_integer()) -> {ok, #role{}, pos_integer()} | {false, binary()}.
skill_lev_up(Role = #role{m_hallows = MHallows = #m_hallows{hallows_list = List}}, HallowsId) ->
    case hallows:get_hallows(Role, HallowsId) of
        false ->
            {false, ?T("该圣器未激活")};
        Hallows = #hallows{step = Step, skill = Skills, rebirth_loss = RebirthLoss} ->
            case lists:keyfind(1, #hallows_skill.pos, Skills) of
                Skill = #hallows_skill{lev = Lev} ->
                    case Lev >= ?hallows_max_skill of
                        true ->
                            {false, ?T("圣技已达最高级")};
                        _ ->
                            case hallows_data:get_skill({HallowsId, Lev}) of
                                {_, [], _} ->
                                    {false, ?T("圣技已达最高级")};
                                {_, LossCfg, StepLimit} ->
                                    Loss = format:val_to_loss(LossCfg, hallows_skill_levup),
                                    case StepLimit > Step of
                                        true ->
                                            {false, util:fbin("圣器需达到~w阶后才能升级", [StepLimit])};
                                        _ ->
                                            case role_gain:do(Role, Loss, #gain_loss_opts{need_notify_fail_item = true}) of
                                                {ok, Role1, _} ->
                                                    {SkillBid, _, _} = hallows_data:get_skill({HallowsId, Lev + 1}),
                                                    NewSkill = Skill#hallows_skill{skill_bid = SkillBid, lev = Lev + 1},
                                                    NewSkills = lists:keystore(1, #hallows_skill.pos, Skills, NewSkill),
                                                    NewRebirthLoss = calc_rebirth_loss(LossCfg, RebirthLoss),
                                                    Hallows1 = Hallows#hallows{skill = NewSkills, rebirth_loss = NewRebirthLoss},
                                                    NewHallows = calc_hallows_attr(Hallows1, Role1),
                                                    NewList = lists:keystore(HallowsId, #hallows.id, List, NewHallows),
                                                    NewMHAllows = MHallows#m_hallows{hallows_list = NewList},
                                                    NewRole = Role1#role{m_hallows = NewMHAllows},
                                                    log:log_gain(Loss, Role, NewRole, ?log_hallows, util:fbin("圣技升级 Id:~w,阶:~w,等级:~w", [HallowsId, Step+1,Lev+1])),
                                                    push_base(NewRole, HallowsId),
%%                                                    NewRole2 = role_trigger:fire(#evt_hallows_step_intensify{}, NewRole),
                                                    {ok, NewRole, Lev+1};
                                                {false, #loss{msg = Msg}} ->
                                                    {false, Msg}
                                            end
                                    end;
                                _ ->
                                    {false, ?T("圣技暂时无法升级")}
                            end
                    end;
                _ ->
                    {false, ?T("该圣技尚未开启")}
            end
    end.

%% @doc 圣技激活
skill_activate(Hallows = #hallows{id = HallowsId, skill = Skills}) ->
    case lists:keyfind(1, #hallows_skill.pos, Skills) of
        #hallows_skill{} -> Hallows;
        _ ->
            NewSkill = init_skills(HallowsId),
            NewSkills = lists:keystore(1, #hallows_skill.pos, Skills, NewSkill),
            Hallows#hallows{skill = NewSkills}
    end.

skill_attr_activate(HallowsId, Skill = #hallows_skill{lev = Lev}) ->
    SkillAttr = hallows_data:skill_attr(HallowsId),
    NAttr = lists:flatten([AttrT || {AttrT, LevLimit} <- SkillAttr, Lev >= LevLimit]),
    NewAttr = item_lib:merge(NAttr, []),
    Skill#hallows_skill{attr = NewAttr}.

%% 激活圣器
activate(Role = #role{m_hallows = MHallows = #m_hallows{hallows_list = List}}, HallowsId) ->
    case hallows:get_hallows(Role, HallowsId) of
        false ->
            NewHallows = init_hallows(HallowsId, Role),
            NewList = lists:keystore(HallowsId, #hallows.id, List, NewHallows),
            Role1 = Role#role{m_hallows = MHallows#m_hallows{hallows_list = NewList}},
            Role2 = hallows_look:open_check(Role1),
            NewRole = role_trigger:fire([#evt_hallows_all_step{}, #evt_hallows_step{}, #evt_hallows_activate{id = HallowsId}], Role2),
            push_activate(NewRole, HallowsId),
            {ok, NewRole};
        _Hallows ->
            ?ERR("[~ts]获得了重复的圣器[~w]", [Role#role.name, HallowsId]),
            {false, ?T("该圣器已激活")}
    end.

init_hallows(HallowsId, Role) ->
    Hallows = #hallows{id = HallowsId, step = 1},
    NHallows = skill_activate(Hallows),
    calc_hallows_attr(NHallows, Role).

init_skills(HallowsId) ->
    {SkillBid, _, _} = hallows_data:get_skill({HallowsId, 1}),
    #hallows_skill{pos = 1, lev = 1, skill_bid = SkillBid}.

%% @doc 使用圣印
-spec use_seal(#role{}, pos_integer(), pos_integer()) -> {false, bitstring()} | {ok, #role{}}.
use_seal(Role = #role{m_hallows = MHallows = #m_hallows{hallows_list = List}}, HallowsId, SealNum) ->
    case hallows:get_hallows(Role, HallowsId) of
        false ->
            {false, ?T("该圣器未激活")};
        Hallows = #hallows{step = Step, seal = OldSealNum, rebirth_loss = RebirthLoss} ->
            LimitNum = hallows_data:seal_limit({HallowsId, Step}),
            case min(max((LimitNum - OldSealNum), 0), SealNum) of
                0 ->
                    {false, ?T("已达到当前阶最大使用数量")};
                LossNum ->
                    LossCfg = [{hallows_data:get_const(id_stone),LossNum}],
                    Loss = format:val_to_loss(LossCfg, use_seal),
                    case role_gain:do(Role, Loss) of
                        {false, #loss{msg = Msg}} ->
                            {false, Msg};
                        {ok, Role1} ->
                            NewRebirthLoss = calc_rebirth_loss(LossCfg, RebirthLoss),
                            Hallows1 = Hallows#hallows{seal = OldSealNum + LossNum, rebirth_loss = NewRebirthLoss},
                            NewHallows = calc_hallows_attr(Hallows1, Role1),
                            NewList = lists:keystore(HallowsId, #hallows.id, List, NewHallows),
                            NewMHAllows = MHallows#m_hallows{hallows_list = NewList},
                            NewRole = Role1#role{m_hallows = NewMHAllows},
                            log:log_gain(Loss, Role, NewRole, ?log_hallows, util:fbin("圣印使用 Id:~w,当前阶~w, 使用:~w,使用后:~w", [HallowsId, Step, LossNum, OldSealNum + LossNum])),
                            push_base(NewRole, HallowsId),
                            {ok, NewRole}
                    end
            end
    end.

%% @doc 重铸返还材料
-spec rebirth(#role{}, pos_integer()) -> {false, binary()} | {ok, #role{}}.
rebirth(Role = #role{m_hallows = MHallows = #m_hallows{hallows_list = HallowsList}}, HallowsId) ->
    case hallows:get_hallows(Role, HallowsId) of
        false ->
            {false, ?T("该圣器未激活")};
%%        #hallows{rebirth_loss = []} ->
%%            {false, ?T("当前无可返还的材料")};
        #hallows{step = Step, lucky = Lucky, seal = Seal, rebirth_loss = GainT, reward = Reward, look_id = LookId, refine_lev = RefineLev} ->
            RefineAward = hallows_refine_data:get_decompose_award({HallowsId, RefineLev}),
            Gain = item_lib:merge(GainT, RefineAward),
            case Gain of
                [] -> {false, ?T("当前无可返还的材料")};
                _ ->
                    GL = format:val_to_gain(Gain, rebirth_hallows),
                    case role_gain:do_notice(Role, GL) of
                        {false, #gain{msg = Msg}} ->
                            {false, Msg};
                        {ok, Role1} ->
                            InitHallows = init_hallows(HallowsId, Role1),
                            NewHallows = InitHallows#hallows{reward = Reward, look_id = LookId},
                            NewHallowsList = lists:keystore(HallowsId, #hallows.id, HallowsList, NewHallows),
                            NRole = Role1#role{m_hallows = MHallows#m_hallows{hallows_list = NewHallowsList}},
                            NewRole = del_timer(NRole, HallowsId),
                            push_base(NewRole, HallowsId),
                            log:log_gain(GL, Role, NewRole, ?log_hallows, util:fbin("重铸圣器Id:~w，阶级:~w 进度:~w 刻印石:~w 精练等级:~w", [HallowsId, Step, Lucky, Seal, RefineLev])),
                            {ok, NewRole}
                    end
            end
    end.

%% 计算重铸需返还的材料
calc_rebirth_loss(Loss, AccLoss) ->
    FilterLoss = [Cfg || Cfg = {ItemId, _} <- Loss, ItemId =/= ?assets_coin],   %% 消耗的金币不返还
    item_lib:merge(AccLoss, FilterLoss).

%% 更新全部圣器属性
-spec calc_all_hallows_attr(#role{}) -> #role{}.
calc_all_hallows_attr(Role = #role{m_hallows = MHallows = #m_hallows{hallows_list = HallowsList}}) ->
    NewHallowsList = [calc_hallows_attr(H, Role) || H = #hallows{} <- HallowsList],
    Role#role{m_hallows = MHallows#m_hallows{hallows_list = NewHallowsList}}.

%% 更新圣器属性,直接存在附加字段里，剩计算
-spec calc_hallows_attr(#hallows{}, #role{}) -> #hallows{}.
calc_hallows_attr(Hallows = #hallows{id = HallowsId, step = Step, seal = Seal, skill = Skills}, Role) ->
    #hallows_data{attr = BaseAttr} = hallows_data:get({HallowsId, Step}),
    NewSkills = [skill_attr_activate(HallowsId, Skill) || Skill = #hallows_skill{} <- Skills],
    SkillAttr =  [Attr || #hallows_skill{attr = Attr} <- NewSkills],
    SealAttr  =  [{AttrId, Val * Seal} || {AttrId, Val} <- hallows_data:get_const(stone_attribute)],
    LookAttr = hallows_look:calc_look_attr(Role),
    TempAttr = calc_tmp_attr(Hallows),
    NewAddAttr = item_lib:merge(lists:flatten(SkillAttr ++ SealAttr ++ LookAttr ++ TempAttr), []),
    NewPower = attr_calc:calc_power(BaseAttr ++ NewAddAttr),
    Hallows#hallows{base_attr = BaseAttr, add_attr = NewAddAttr, power = NewPower, skill = NewSkills}.

%%%% 领取奖励
%%reward(Role = #role{m_hallows = MHallows = #m_hallows{hallows_list = List}}, HallowsId, RewardId) ->
%%    case hallows:get_hallows(Role, HallowsId) of
%%        false ->
%%            {false, ?T("该圣器尚未激活")};
%%        Hallows = #hallows{step = Step, reward = Reward} ->
%%            case Step >= RewardId of
%%                false ->
%%                    {false, ?T("未达到领取条件")};
%%                _ ->
%%                    case lists:member(RewardId, Reward) of
%%                        true ->
%%                            {false, ?T("已领取该奖励")};
%%                        _ ->
%%                            case hallows_data:get({HallowsId, RewardId}) of
%%                                #hallows_data{reward = []} ->
%%                                    {false, ?T("该奖励为空")};
%%                                #hallows_data{reward = RewardCfg} ->
%%                                    GL = format:val_to_gain(RewardCfg, hallows_reward),
%%                                    case role_gain:do_notice(Role, GL) of
%%                                        {false, #gain{msg = Msg}} ->
%%                                            {false, Msg};
%%                                        {ok, Role1} ->
%%                                            NewReward = [RewardId | Reward],
%%                                            NewHallows = Hallows#hallows{reward = NewReward},
%%                                            NewList = lists:keystore(HallowsId, #hallows.id, List, NewHallows),
%%                                            NewMHAllows = MHallows#m_hallows{hallows_list = NewList},
%%                                            NewRole = Role1#role{m_hallows = NewMHAllows},
%%                                            sys_conn:pack_send(24109, {HallowsId, NewReward}),
%%                                            log:log_gain(GL, Role, NewRole, ?log_hallows, util:fbin("领取圣器奖励 Id:~w，奖励~w", [HallowsId, RewardId])),
%%                                            {ok, NewRole}
%%                                    end;
%%                                _ ->
%%                                    {false, ?T("不存在的奖励")}
%%                            end
%%                    end
%%            end
%%    end.
%%
%%%% 已领取奖励列表
%%-spec push_reward(#role{}, pos_integer()) -> ok.
%%push_reward(Role, HallowsId) ->
%%    case hallows:get_hallows(Role, HallowsId) of
%%        false ->
%%            sys_conn:pack_send(24109, {HallowsId, []}),
%%            ok;
%%        #hallows{reward = Reward} ->
%%            sys_conn:pack_send(24109, {HallowsId, Reward}),
%%            ok
%%    end.

%% 根据幸运值计算临时变量  公式 = 当前幸运值/幸运值上限 * (下阶属性 - 本阶属性) * 常量
calc_tmp_attr(#hallows{step = Step, id = HallowsId, lucky = Lucky}) ->
    case Step >= ?hallows_max_step orelse Lucky =:= 0 of
        true ->
            [];
        _ ->
            #hallows_data{attr = Attr1, max_lucky = MaxLucky} = hallows_data:get({HallowsId, Step}),
            #hallows_data{attr = Attr2} = hallows_data:get({HallowsId, Step + 1}),
            Attr3 = do_calc_tmp_attr(Attr2, Attr1, []),
            Ratio = hallows_data:get_const(temporary_ratio),
            [{AttrId, util:uround( (Lucky/MaxLucky) * Val * (Ratio/1000))} || {AttrId, Val} <- Attr3]
    end.
do_calc_tmp_attr([], _, Acc) ->
    Acc;
do_calc_tmp_attr([{AttrId, Val}|Rest], Attr, AccAttr) ->
    case lists:keyfind(AttrId, 1, Attr) of
        false ->
            do_calc_tmp_attr(Rest, Attr, AccAttr);
        {_, OldVal} ->
            do_calc_tmp_attr(Rest, Attr, [{AttrId, max(0, Val - OldVal)}|AccAttr])
    end.

%% @doc 检查新任务
check_new_quest(Role = #role{m_hallows = #m_hallows{quest_list = QuestList}}) ->
    case role_misc:check_open_cond([hallows_data:get_const(hallows_open)], Role) of
        true ->
            Flag = util:if_true(QuestList =:= [], init, add),
            do_check_new_quest(hallows_data:list_quest(), [], Role, Flag);
        _ ->
            Role
    end.
do_check_new_quest([], CliQuest, Role, _Flag) ->
    case CliQuest of
        [_ | _] -> push_quest(Role, CliQuest);
        _ -> skip
    end,
    Role;
do_check_new_quest([Id | T], CliQuest, Role = #role{m_hallows = MHallows = #m_hallows{quest_list = QuestList, hallows_list = HallowsList}}, Flag) ->
    #hallows_quest_data{hid = HId, progress = Progress} = hallows_data:get_quest(Id),
    case lists:keymember(HId, #hallows.id, HallowsList) of
        true ->
            do_check_new_quest(T, CliQuest, Role, Flag);
        false ->
            case lists:keymember(Id, #quest.id, QuestList) of 
                true ->
                    do_check_new_quest(T, CliQuest, Role, Flag);
                _ ->
                    Progress1 = quest_prog_init:do(Role, Progress, Id),
                    Finish = case [false || #quest_progress{finish = ?false} <- Progress1] of
                                 [] -> ?true;
                                 _ -> ?false
                             end,
                    {NewProgress, Role1} = quest:load_progress(Progress1, hallows_quest, Id, [], Role),
                    NewQuest = #quest{id = Id, finish = Finish, progress = NewProgress},
                    NewQuestList = [NewQuest | QuestList],
                    NRole = Role1#role{m_hallows = MHallows#m_hallows{quest_list = NewQuestList}},
                    NewCliQuest = [NewQuest | CliQuest],
                    do_check_new_quest(T, NewCliQuest, NRole, Flag)
            end
    end.

%% @doc 当前正在做的圣器ID
current_hallows(#role{m_hallows = #m_hallows{hallows_list = []}}) -> 1;
current_hallows(#role{m_hallows = #m_hallows{hallows_list = HallowsList}}) ->
    (list_util:keymax(HallowsList, #hallows.id))#hallows.id + 1.


%% @doc 角色升级
-spec level_up(#role{}, #role{}) -> {ok, #role{}}.
level_up(_, Role = #role{m_hallows = #m_hallows{quest_list = [], hallows_list = []}}) ->
    {ok, check_new_quest(Role)};
level_up(_, Role) ->
    {ok, Role}.

%% @doc 角色通关副本
pass_dun(Role = #role{m_hallows = #m_hallows{quest_list = [], hallows_list = []}}) ->
    NRole = check_new_quest(Role),
    push_quest(NRole),
    NRole;
pass_dun(Role) ->
    Role.

%% @doc 任务进度更新
-spec update_quest(#role{}, #quest{}, #quest_progress{}) -> #role{}.
update_quest(Role = #role{m_hallows = MHallows = #m_hallows{quest_list = QuestList}}, Q = #quest{id = QuestId, progress = P}, Progress = #quest_progress{id = ProgressId}) ->
    NewP = lists:keyreplace(ProgressId, #quest_progress.id, P, Progress),
    case [false || #quest_progress{finish = ?false} <- NewP] of
        [] -> %% 所有进度完成 本成就可提交
            NewQuest = Q#quest{progress = NewP, finish = ?true},
            NewQuestList = lists:keyreplace(QuestId, #quest.id, QuestList, NewQuest),
            NewRole = Role#role{m_hallows = MHallows#m_hallows{quest_list = NewQuestList}},
            push_quest(NewRole, [NewQuest]),
            NewRole;
        _ -> %% 有进度没完成 还不能提交
            NewQuest = Q#quest{progress = NewP},
            NewQuestList = lists:keyreplace(QuestId, #quest.id, QuestList, NewQuest),
            push_quest(Role, [NewQuest]),
            Role#role{m_hallows = MHallows#m_hallows{quest_list = NewQuestList}}
    end.

%% @doc 提交任务
-spec commit_quest(#role{}, Id::pos_integer()) -> {false, binary()} | {ok, #role{}}.
commit_quest(Role = #role{m_hallows = MHallows = #m_hallows{quest_list = QuestList}}, Id) ->
    case hallows_data:get_quest(Id) of 
        #hallows_quest_data{items = Items, hid = HId} ->
            case check_can_commit_quest(Role, HId) of 
                true ->
                    case lists:keyfind(Id, #quest.id, QuestList) of 
                        #quest{finish = ?quest_status_reward} ->
                            {false, ?T("任务已提交")};
                        Q = #quest{finish = ?quest_status_true} ->
                            GL = format:val_to_gain(Items, hallows_quest),
                            case role_gain:do_notice(Role, GL) of 
                                {false, #gain{msg = Msg}} ->
                                    {false, Msg};
                                {ok, Role1} ->
                                    NewQuest = Q#quest{finish = ?quest_status_reward},
                                    NewQuestList = lists:keyreplace(Id, #quest.id, QuestList, NewQuest),
                                    NRole = check_activate(Role1#role{m_hallows = MHallows#m_hallows{quest_list = NewQuestList}}, HId),
                                    push_quest(NRole, [NewQuest]),
                                    log:log_gain(GL, Role, NRole, ?LS("圣器任务"), util:fbin("id:~w", [Id])),
                                    {ok, NRole}
                            end;
                        #quest{} ->
                            {false, ?T("任务未完成")};
                        _ ->
                            {false, ?T("任务不存在")} 
                    end;
                {false, Reason} ->
                    {false, Reason} 
            end;
        _ ->
            {false, ?T("奖励已通过邮件发放，请重新登录")}
    end.
check_can_commit_quest(_Role, 1) ->
    true;
check_can_commit_quest(#role{m_hallows = #m_hallows{hallows_list = List}}, HId) ->
    case lists:keymember(HId - 1, #hallows.id, List) of 
        true -> true;
        _ -> {false, ?T("需要先激活上一把神器")}
    end.

check_activate(Role = #role{m_hallows = #m_hallows{quest_list = QuestList}}, HId) ->
    Fun = fun(QId) ->
        case lists:keyfind(QId, #quest.id, QuestList) of
            #quest{finish = ?quest_status_reward} -> true;
            _ -> false 
        end 
    end,
    case lists:all(Fun, hallows_data:type_quest(HId)) of 
        true ->
            case activate(Role, HId) of 
                {ok, NRole} ->
                    NRole;
                _ ->
                    Role 
            end;
        _ -> Role 
    end.

login_check_activate(Role) ->
    HIds = [1,2,3,4,5], %% 因删除任务导致需要提前检查是否激活神器的ID
    do_login_check_activate(Role, HIds).

do_login_check_activate(Role, []) ->
    Role;
do_login_check_activate(Role, [HId | Other]) ->
    case get_hallows(Role, HId) of
        #hallows{} ->
            do_login_check_activate(Role, Other);
        _ ->
            NRole = check_activate(Role, HId),
            do_login_check_activate(NRole, Other)
    end.

compensate(Role = #role{m_hallows = #m_hallows{quest_list = QuestList}}, OldQuestList) ->
    CurrentId = current_hallows(Role),
    FinishNum = length([QId || #quest{id = QId, finish = ?quest_status_true} <- OldQuestList, not lists:keymember(QId, #quest.id, QuestList), QId div 100 =:= CurrentId]),  %% 删除的任务已完成，则补偿
    case FinishNum =/= 0 of
        true ->
            {ok, RoleT} = mail:add(Role, {?T("神器任务奖励发放"), ?T("亲爱的冒险者，由于本次神器任务调整，您有部分奖励未领取，特通过邮件发放，请查收！"), [{?assets_gold, min(100, 50 * FinishNum)}], [], ?T("神器任务补进度"), ?day_s + date:unixtime()}),
            RoleT;
        _ -> Role
    end.

attr_sub(OldHallows, NewHallows) ->
    OldAttr = calc_tmp_attr(OldHallows),
    NewAttr = calc_tmp_attr(NewHallows),
    attr_sub(NewAttr, OldAttr, []).
attr_sub([], _, L) -> L;
attr_sub([{Id, Val} | T], OldAttr, L) ->
    case lists:keyfind(Id, 1, OldAttr) of
        {_, OldVal} when Val > OldVal ->
            attr_sub(T, OldAttr, [{Id, Val - OldVal} | L]);
        false ->
            attr_sub(T, OldAttr, [{Id, Val} | L]);
        _ ->
            attr_sub(T, OldAttr, L)
    end.
