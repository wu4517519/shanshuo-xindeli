%%----------------------------------------------------
%% GM命令配置
%% @author yeahoo2000@gmail.com
%% @end
%%----------------------------------------------------
-module(gm_cmd).
-export([
        do/2
        ,cmds/0
        ,save/0
        ,clone_account/2
    ]
).
-compile(export_all).
-include("common.hrl").
-include("gm.hrl").
-include("role.hrl").
-include("assets.hrl").
-include("gain.hrl").
-include("trigger.hrl").
-include("attr.hrl").
-include("link.hrl").
-include("pos.hrl").
-include("var.hrl").
-include("mail.hrl").
-include("log.hrl").
-include("item.hrl").
-include("package.hrl").
-include("vip.hrl").
-include("combat.hrl").
-include("exchange.hrl").
-include("guild.hrl").
-include("role_misc.hrl").
-include("quest.hrl").
-include("charge.hrl").
-include("notice.hrl").
-include("formation.hrl").
-include("say.hrl").
-include("dungeon.hrl").
-include("role_auth.hrl").
-include("partner.hrl").
-include("element_temple.hrl").
-include("holiday.hrl").
-include("break_egg.hrl").
-include("holiday_personal_gift.hrl").
-include("arena.hrl").
-include("holiday_term_begins.hrl").
-include("holiday_petard.hrl").
-include("encounter.hrl").
-include("login.hrl").
-include("holiday_optional_lottery.hrl").

%% @doc 导出GM命令到文件
-spec save() -> ok.
save() ->
    Content = help(cmds()),
    File = "./gm_cmd.txt",
    case file:write_file(File, Content) of
        ok -> ?P("> 已生成GM命令文件: ~ts~n", [File]);
        Err1 -> ?P("> 生成文件[~ts]时发生异常: ~w~n", [File, Err1])
    end.

%% @doc 命令定义
-spec cmds() -> [#gm_cmd{}].
cmds() ->
    [
        #gm_cmd{
            cmd = "help"
            ,args = [
                {string, "GM命令关键词, 不填为所有", ""}
            ]
            ,desc = "显示相关GM命令帮助信息"
            ,do = fun([Str], _Role) ->
                    Cmds = [Cmd || Cmd = #gm_cmd{cmd = Desc} <- cmds(), re:run(Desc, Str, [{capture, none}, caseless, unicode]) =:= match],
                    {reply, help(Cmds)}
            end
        }
        ,#gm_cmd{
            cmd = "不存档"
            ,args = [
            ]
            ,desc = "本次登录所有角色变化状态不存档, 如果备份 则为备份状态"
            ,do = fun([], _Role = #role{s_event = ?event_normal}) ->
                    put(role_bak_flag, true),
                    ok;
                ([], _Role) ->
                    {false, "当前不能进行此操作"}
            end
        }

        ,#gm_cmd{
            cmd = "存档"
            ,args = [
            ]
            ,desc = "登录所有角色变化状态存档, (配合 永久不存档 使用)"
            ,do = fun([], Role = #role{s_event = ?event_normal}) ->
                    {ok, var:del_var(Role, other, role_bak_flag)};
                ([], _Role) ->
                    {false, "当前不能进行此操作"}
            end
        }
        ,#gm_cmd{
            cmd = "永不存档"
            ,args = [
            ]
            ,desc = "以后每次登录所有角色变化状态不存档, 如果备份 则为备份状态 直到存档命令出现 注意：本操作会备份一次"
            ,do = fun([], Role = #role{s_event = Event}) when Event =:= ?event_normal ->
                    NRole = var:set_var(Role, other, role_bak_flag, 1),
                    put(role_bak, NRole),
                    {ok, NRole};
                ([], _Role) ->
                    {false, "当前不能进行此操作"}
            end
        }
        ,#gm_cmd{
            cmd = "备份"
            ,args = [
            ]
            ,desc = "登记角色当前状态"
            ,do = fun([], Role = #role{s_event = ?event_normal}) ->
                    put(role_bak, Role),
                    ok;
                ([], _Role) ->
                    {false, "当前不能进行此操作"}
            end
        }
        ,#gm_cmd{
            cmd = "开启回归活动"
            ,args = [
            ]
            ,desc = "开启回归活动"
            ,do = fun([], Role = #role{login = Login = #login{}}) ->
                Now = date:unixtime(),
                Role2 = Role#role{login =Login#login{prev_logout_time = Now - ?day_s(30) - 1}},
                {ok, Role2}
                  end
        }
        ,#gm_cmd{
            cmd = "还原"
            ,args = [
            ]
            ,desc = "将当前角色返回前一次备份状态"
            ,do = fun([], _Role = #role{s_event = ?event_normal}) ->
                    case get(role_bak) of
                        Role = #role{} ->
                            {ok, Role};
                        _ ->
                            {reply, ?T("当前没有备份过角色状态记录")}
                    end;
                ([], _Role) ->
                    {false, "当前不能进行此操作"}
            end
        }
        ,#gm_cmd{
            cmd = "clone"
            ,args = [
                {string, "账号名"}
                ,{string, "服务器ID", "undefined"}
            ]
            ,desc = "克隆当前角色到指定角色"
            ,do = fun([Account, ToSrvIdT], Role) ->
                    ToSrvId = util:if_true(ToSrvIdT == "undefined", sys_env:get(server_id), list_to_binary(ToSrvIdT)),
                    case cluster_lib:call(ToSrvId, ?MODULE, clone_account, [Account, Role]) of
                        {reply, Msg} -> {reply, Msg};
                        _ -> {reply, "克隆失败"}

                    end
                  end
        }
        ,#gm_cmd{
            cmd = "全服存档"
            ,args = [
                {bin, "Key"}
            ]
            ,desc = "存档角色到中央服"
            ,do = fun([Key], Role) ->
                    c_gm_mgr:save(Key, Role),
                    ok
                  end
        }
        ,#gm_cmd{
            cmd = "全服读档"
            ,args = [
                {bin, "Key"}
                ,{bin, "account"}
            ]
            ,desc = "读档中央服存档角色到当前服"
            ,do = fun([Key, Account], _Role) ->
                    c_gm_mgr:clone(Key, Account)
                  end
        }
        ,#gm_cmd{
            cmd = "正常状态"
            ,args = [
            ]
            ,desc = "正常状态"
            ,do = fun([], Role) ->
                    NewRole = Role#role{s_event = ?event_normal, s_event_pid = undefined},
                    {ok, NewRole}
            end
        }
        ,#gm_cmd{
            cmd = "重载个推礼包"
            ,args = [
            ]
            ,desc = "重载个推礼包"
            ,do = fun([], Role = #role{m_holiday_personal_gift = MHPG = #m_holiday_personal_gift{}}) ->
                NewRole = Role#role{m_holiday_personal_gift = MHPG#m_holiday_personal_gift{period = 0}},
                {ok, NewRole}
                  end
        }
        ,#gm_cmd{
            cmd = "匹配个推礼包"
            ,args = [
                {int, "值", 0}
            ]
            ,desc = "匹配个推礼包"
            ,do = fun([Id], Role = #role{m_holiday_personal_gift = MHolidayPersonalGift = #m_holiday_personal_gift{ext = Ext}}) ->
                NewRole = case holiday_personal_gift_data:get_award1(Id) of
                              {_, LimitCount} ->
                                  NewExt = lists:keystore(?holiday_personal_gift_pop, 1, Ext, {?holiday_personal_gift_pop, ?true}),
                                  Role#role{m_holiday_personal_gift = MHolidayPersonalGift#m_holiday_personal_gift{award_id = Id, count = 0, limit_count = LimitCount, ext = NewExt}};
                              _ ->
                                  Role
                          end,
                {ok, NewRole}
                  end
        }
        ,#gm_cmd{
            cmd = "开学副本下阶段"
            ,args = [
                {int, "是否重置", 1}
            ]
            ,desc = "开学副本下阶段"
            ,do = fun([Flag], Role = #role{m_holiday_term_begins = HB = #m_holiday_term_begins{}}) ->
                case Flag == 1 of
                    true ->
                        holiday_term_begins_mgr:info({get_group}),
                        holiday_term_begins_mgr:info(upload_data),
                        erlang:send_after(8000, whereis(holiday_term_begins_mgr), match_boss);
                    _ ->
                        skip
                end,
                Now = date:unixtime(),
                NewOrderEndTime = Now - 1,
                NewBossEndTime = NewOrderEndTime + ?hour_s(48) - 30*60,
                NewRole = Role#role{m_holiday_term_begins = HB#m_holiday_term_begins{order_endtime = NewOrderEndTime, boss_endtime = NewBossEndTime}},
                holiday_term_begins:push(NewRole),
            {ok, NewRole}
                  end
        }
        ,#gm_cmd{
            cmd = "开学副本结算阶段"
            ,args = [
            ]
            ,desc = "开学副本结算阶段"
            ,do = fun([], Role = #role{m_holiday_term_begins = HB = #m_holiday_term_begins{}}) ->
                Now = date:unixtime(),
                NewBossEndTime = Now - 1,
                NewOrderEndTime = NewBossEndTime - ?hour_s(47) - 30*60 -1,
                NewRole = Role#role{m_holiday_term_begins = HB#m_holiday_term_begins{order_endtime = NewOrderEndTime, boss_endtime = NewBossEndTime}},
                holiday_term_begins:push(NewRole),
                {ok, NewRole}
                  end
        }
        ,#gm_cmd{
            cmd = "开学副本重载"
            ,args = [
            ]
            ,desc = "开学副本重载"
            ,do = fun([], Role = #role{m_holiday_term_begins = HB = #m_holiday_term_begins{}}) ->
                NewRole = Role#role{m_holiday_term_begins = HB#m_holiday_term_begins{camp_id = 0}},
                holiday_term_begins:push(NewRole),
                holiday_term_begins_mgr:info({get_group}),
                holiday_term_begins_mgr:info({clear_data}),
                {ok, NewRole}
             end
        }
        ,#gm_cmd{
            cmd = "开学副本匹配"
            ,args = [
                {int, "轮次", 1}
                ,{int, "活跃人数", 500}
                ,{int, "世界等级", 150}
                ,{int, "捐献试卷", 5000}
            ]
            ,desc = "开学副本重载"
            ,do = fun([Round, ActNum, WorldLev, PaperNum], Role = #role{m_holiday_term_begins = HB = #m_holiday_term_begins{}}) ->
                case sys_env:get(term_main_srv) of
                    undefined ->
                        holiday_term_begins_mgr:info({gm_match_boss, Round, ActNum, WorldLev, PaperNum});
                    _ ->
                        cluster_group:cast_main(holiday_term_begins_mgr, info, [{gm_match_boss, Round, ActNum, WorldLev, PaperNum}])
                end,
                NRole = Role#role{m_holiday_term_begins = HB#m_holiday_term_begins{round = Round}},
                holiday_term_begins:push(NRole),
                {ok, NRole}
            end
        }
        ,#gm_cmd{
            cmd = "花火大会重载"
            ,args = [
            ]
            ,desc = "花火大会重载"
            ,do = fun([], Role = #role{m_holiday_petard = HB = #m_holiday_petard{}}) ->
                NewRole = Role#role{m_holiday_petard = HB#m_holiday_petard{camp_id = 0}},
                sys_env:save(holiday_petard_campid, 0),
                holiday_mgr:reload(),
                {ok, NewRole}
            end
        }
        ,#gm_cmd{
            cmd = "红包过期"
            ,args = [
            ]
            ,desc = "红包过期"
            ,do = fun([], Role) ->
                holiday_petard:gm_red_past_time(Role),
                ok
            end
        }
        ,#gm_cmd{
            cmd = "加经验"
            ,args = [
                {int, "值", 0}
            ]
            ,desc = "增加角色经验"
            ,do = fun([Val], Role) ->
                    role_gain:do(Role, [#gain{label = exp, val = Val}])
            end
        }
        ,#gm_cmd{
            cmd = "设等级"
            ,args = [
                {int, "值", 50}
            ]
            ,desc = "设置当前角色的等级"
            ,do = fun([Val], Role = #role{}) ->
                    case Val > ?max_lev of
                        true -> {ok, Role};
                        false ->
                            NewRole = Role#role{lev = Val, uplev_time = date:unixtime(), is_gain = ?true},
                            role_lib:push_base_info(NewRole),
                            {ok, NewRole}
                    end
            end
        }
        ,#gm_cmd{
            cmd = "设元宝"
            ,args = [
                {int, "值", 999999999}
            ]
            ,desc = "设置当前角色的元宝数量"
            ,do = fun([Val], Role = #role{assets = Assets}) ->
                    NewRole = Role#role{assets = Assets#assets{gold = Val}},
                    role_lib:push_assets(NewRole),
                    {ok, NewRole}
            end
        }
        ,#gm_cmd{
            cmd = "设铜钱"
            ,args = [
                {int, "值", 999999999}
            ]
            ,desc = "设置当前角色的铜钱数量"
            ,do = fun([Val], Role = #role{assets = Assets}) ->
                    NewRole = Role#role{assets = Assets#assets{coin = Val}},
                    role_lib:push_assets(NewRole),
                    {ok, NewRole}
            end
        }
        ,#gm_cmd{
            cmd = "设体力"
            ,args = [
                {int, "值", 100}
            ]
            ,desc = "设置体力值"
            ,do = fun([Val], Role = #role{assets = Assets}) ->
                    NRole = Role#role{assets = Assets#assets{energy = Val, energy_time = 0}},
                    NewRole = assets:check_energy_timer(NRole),
                    role_lib:push_assets(NewRole),
                    {ok, NewRole}
            end
        }
        ,#gm_cmd{
            cmd = "活动重载"
            ,args = [
            ]
            ,desc = "活动重载"
            ,do = fun([], _Role) ->
                    holiday_mgr:reload(),
                    ok
            end
        }
        ,#gm_cmd{
            cmd = "活动排行榜"
            ,args = [
                {int, "BID"}
            ]
            ,desc = "发放活动排行榜奖励"
            ,do = fun([Bid], _Role) ->
                    holiday_mgr:info({apply, {holiday_rule_rank, apply_reward, [Bid, #{flag => reward}]}}),
                    ok
            end
        }
        ,#gm_cmd{
            cmd = "查看活动偏移小时"
            ,args = [
            ]
            ,desc = "查看活动偏移小时"
            ,do = fun([], _Role) ->
                   Hour = holiday_mgr:get_holiday_hour(),
                   {reply, util:fbin("当前活动偏移~ts小时", [color:string(orange, Hour)])}
            end

        }
        ,#gm_cmd{
            cmd = "设活动偏移小时"
            ,args = [
                {int, "小时", 1}
            ]
            ,desc = "设活动偏移小时"
            ,do = fun([Hour], Role) ->
                   ?DEBUG("[~ts]设置了活动偏移小时[OffsetHour:~w]", [Role#role.name, Hour]),
                   holiday_mgr:set_holiday_hour(Hour),
                   cluster_lib:cast(center, holiday_mgr, set_holiday_hour, [Hour]),
                   notice:broadcast(sys_top, util:fbin("~ts设置了活动偏移小时~ts", [color:format({role, Role#role.name}), color:string(orange, Hour)])),
                   ok
            end

        }
        ,#gm_cmd{
            cmd = "称号过期"
            ,args = [
            ]
            ,desc = "称号过期"
            ,do = fun([], Role) ->
                    NewRole = honor:set_overdue(Role),
                    {ok, NewRole}
                  end
        
        }
        ,#gm_cmd{
            cmd = "禁言自己"
            ,args = [
            ]
            ,desc = "禁言自己"
            ,do = fun([], Role = #role{id = {Rid, SrvId}}) ->
                say_mgr:info({del_say, {Rid,SrvId}}),
                ok
                  end
        
        }
        ,#gm_cmd{
            cmd = "设会长离线天数"
            ,args = [
                {int, "天"}
            ]
            ,desc = "设会长离线天数"
            ,do = fun([Day], #role{guild_bag = #guild_bag{pid = GPid}}) ->
                guild:apply(async, GPid, {guild_handle, gm_apply_set_offtime, [{Day}]}),
                ok
                  end
        }
        ,#gm_cmd{
            cmd = "重置积天豪礼"
            ,args = [
                {int, "周期"}
            ]
            ,desc = "重置积天豪礼"
            ,do = fun([Period], Role) ->
                case holiday_accumulate:gm_read_award(Role, Period) of
                    {ok, NewRole} ->
                        {ok, NewRole};
                    _ ->
                        {reply, "重置失败"}
                end
                  end
        }
        ,#gm_cmd{
            cmd = "设活动偏移时间"
            ,args = [
                {int, "年", 2017}
                ,{int, "月", 1}
                ,{int, "日", 1}
                ,{int, "时", 0}
                ,{int, "分", 0}
                ,{int, "秒", 0}
            ]
            ,desc = "设活动偏移时间"
            ,do = fun(_Offset = [Year, Month, Day, HH, MM, SS], Role) ->
                    Time = date:datetime_to_seconds({{Year,Month,Day},{HH,MM,SS}}),
                    Now = date:unixtime(),
                    case Time >= Now of
                        true ->
                            OffsetHour = util:floor((Time - Now) div ?hour_s) + 1,
                            ?DEBUG("[~ts]设置了活动偏移时间[Offset:~w][OffsetHour:~w]", [Role#role.name, _Offset, OffsetHour]),
                            holiday_mgr:set_holiday_hour(OffsetHour),
                            cluster_lib:cast(center, holiday_mgr, set_holiday_hour, [OffsetHour]),
                            notice:broadcast(sys_top, util:fbin("~ts设置了活动偏移时间~w/~w/~w ~w:~w:~w", [color:format({role, Role#role.name}), Month, Day, Year, HH, MM, SS])),
                            ok;
                        false ->
                            {reply, "活动偏移时间有误"}
                    end
            end
        }
        ,#gm_cmd{
            cmd = "获取物品"
            ,args = [
                {bin, "物品名/ID"}
                ,{int, "数量", 1}
                ,{int, "绑定", 1}
                ,{int, "飞向", 0}
            ]
            ,desc = "获取指定物品"
            ,do = fun([Str, Num, Bind, MoveTo], Role) ->
                Bid = case catch list_to_integer(binary_to_list(Str)) of
                    Val when is_integer(Val) -> Val;
                    _Err ->
                        Fun = fun(Id, Ret) ->
                            case item_data:get(Id) of
                                #item_base{name = Str} -> Id;
                                _ -> Ret
                            end
                        end,
                        lists:foldl(Fun, 0, item_data:all())
                  end,
                case role_gain:do_notice(Role, format:val_to_gain([{Bid,Bind, Num}], #gain{flag = default_iflag, move_to = MoveTo})) of
                    {ok, NRole} ->
                        {ok, NRole};
                    Err ->
                        ?ERR("[~ts]获取物品失败{Bid:~w, Num:~w, Bind:~w}Err:~w", [Role#role.name, Bid, Num, Bind, Err]),
                        {reply, "获取物品失败"}
                end
            end
        }
        ,#gm_cmd{
            cmd = "扣除物品"
            ,args = [
                {bin, "物品名/ID"}
                ,{int, "数量", 1}
            ]
            ,desc = "扣除指定物品"
            ,do = fun([Str, Num], Role) ->
                Bid = case catch list_to_integer(binary_to_list(Str)) of
                    Val when is_integer(Val) -> Val;
                    _Err ->
                        Fun = fun(Id, Ret) ->
                            case item_data:get(Id) of
                                #item_base{name = Str} -> Id;
                                _ -> Ret
                            end
                        end,
                        lists:foldl(Fun, 0, item_data:all())
                  end,
                case role_gain:do_notice(Role, format:val_to_loss([{Bid,Num}], default_iflag)) of
                    {ok, NRole} ->
                        {ok, NRole};
                    _ ->
                        {reply, "扣除物品失败"}
                end
            end
        }
        ,#gm_cmd{
            cmd = "清空红钻"
            ,args = []
            ,desc = "清空背包"
            ,do = fun([], Role = #role{assets = Assets}) ->
                {ok, Role#role{assets = Assets#assets{red_gold = 0}}}
            end
        }
        ,#gm_cmd{
            cmd = "清空背包"
            ,args = []
            ,desc = "清空背包"
            ,do = fun([], Role = #role{p_bag = Bag = #package{volume = Volume, type = Type, items = Items}}) ->
                    package:push_item_info(del, Role, [{Type, Items}]),
                    {ok, Role#role{p_bag = Bag#package{items = [], free_cell = ?free_cell(1, Volume)}}}
            end
        }
        ,#gm_cmd{
            cmd = "清空邮件"
            ,args = []
            ,desc = "清空邮件"
            ,do = fun([], Role = #role{}) ->
                    {ok, Role#role{m_mail = []}}
            end
        }
        ,#gm_cmd{
            cmd = "清空装备背包"
            ,args = []
            ,desc = "清空装备背包"
            ,do = fun([], Role = #role{p_eqm = Bag = #package{volume = Volume, type = Type, items = Items}}) ->
                      package:push_item_info(del, Role, [{Type, Items}]),
                      {ok, Role#role{p_eqm = Bag#package{items = [], free_cell = ?free_cell(1, Volume)}}}
            end
        }
        ,#gm_cmd{
            cmd = "点金加速"
            ,args = [
            ]
            ,desc = "点金加速"
            ,do = fun([], Role) ->
	    	    convert:gm(Role, {clear_coin_timer})
            end
        }
        ,#gm_cmd{
            cmd = "物品飞向"
            ,args = [
            ]
            ,desc = "物品飞向"
            ,do = fun([], _Role) ->
                role:pack_send(12742, {[{10004, 0, 1, 0, 1}, {10004, 0, 1, 0, 2}], 0}),
	    	    ok
            end
        }
        ,#gm_cmd{
            cmd = "测试协议包"
            ,args = [
                {int, "数量", 100}
            ]
            ,desc = "测试压力包"
            ,do = fun([_Val], Role) ->
	    	  {ok, Role}
            end
        }
        ,#gm_cmd{
            cmd = "lookup"
            ,args = [
                {string, "字段名", "m_pet"}
                ,{int, "二级字段位置(0为所有)", 0}
                ,{int, "返回方式(0:可视 1:原样)", 0}
            ]
            ,desc = "查看角色数据"
            ,do = fun([Filed, Pos, Mod], Role) ->
                    F = list_to_atom(Filed),
                    L = ?record_to_tuplelist(role, Role),
                    Fun = fun(Val) when Mod =:= 0 andalso is_list(Val) ->
                            {reply, util:fbin("~ts ==> ~w", [Filed, Val])};
                        (Val) ->
                            {reply, util:fbin("~ts ==> ~w", [Filed, Val])}
                    end,
                    case lists:keyfind(F, 1, L) of
                        {_, Val} when Pos =:= 0 -> Fun(Val);
                        {_, Val} -> Fun(element(Pos, Val));
                        _ -> {reply, "查找不到内容"}
                    end
            end
        }
        ,#gm_cmd{
            cmd = "lookget"
            ,args = [
                {string, "字段名", "plot_pause_list"}
            ]
            ,desc = "查看角色进程字典数据"
            ,do = fun([Filed], _Role) ->
                    F = list_to_atom(Filed),
                    {reply, util:fbin("~ts ==> ~w", [Filed, get(F)])}
            end
        }
        ,#gm_cmd{
            cmd = "lookfun"
            ,args = [
                {atom, "模块名"}
                ,{atom, "方法名"}
                ,{string, "参数", "[]"}
            ]
            ,desc = "查看方法返回"
            ,do = fun([Mod, F, A], Role) ->
                    {ok, Args} = util:string_to_term(A),
                    Fun1 = fun(role) -> Role;
                        (A1) -> A1
                    end,
                    Ret = erlang:apply(Mod, F, [Fun1(A1) || A1 <- Args]),
                    {reply, util:fbin("结果:~w", [Ret])}
            end
        }

        ,#gm_cmd{
            cmd = "清空变量"
            ,args = [
                {int, "类型(默认是所有)", 0}
            ]
            ,desc = "清空变量"
            ,do = fun([0], Role = #role{m_var = MVar}) ->
                    NRole = Role#role{m_var = MVar#m_var{day_vars = [], five_vars = [], week_vars = [], month_vars = [], timeout_vars = [], acc_vars = [], other_vars = []}},
                    {ok, NRole};
                ([Type], Role = #role{m_var = MVar = #m_var{day_vars = DayVars, acc_vars = AccVars}}) ->
                    NRole = Role#role{m_var = MVar#m_var{day_vars = lists:keydelete(Type, 1, DayVars), acc_vars = lists:keydelete(Type, 1, AccVars)}},
                    {ok, NRole}
            end
        }

        ,#gm_cmd{
            cmd = "清空天变量"
            ,args = [
            ]
            ,desc = "清空天变量"
            ,do = fun([], Role = #role{m_var = MVar}) ->
                    NRole = Role#role{m_var = MVar#m_var{day_vars = [], five_vars = []}},
                    {ok, NRole}
            end
        }

        ,#gm_cmd{
            cmd = "设置变量"
            ,args = [
                {int, "类型", 0}
                ,{int, "值", 0}
                ,{atom, "day/acc/other", day}
            ]
            ,desc = "设置变量"
            ,do = fun([Type, Val, Label], Role) ->
                    NRole = var:set_var(Role, Label, Type, Val),
                    {ok, NRole}
            end
        }
        ,#gm_cmd{
            cmd = "设置列表变量"
            ,args = [
                {int, "类型", 0}
                ,{int, "键", 0}
                ,{int, "值", 0}
                ,{atom, "day/acc/other/five", day}
            ]
            ,desc = "设置变量"
            ,do = fun([Type, Key, Val, Label], Role) ->
                    NRole = var:set_list_val(Role, Label, Type, Key, Val),
                    {ok, NRole}
            end
        }
        ,#gm_cmd{
            cmd = "新战令天数"
            ,args = [
                {int, "类型", 1}
            ]
            ,desc = "新战令天数"
            ,do = fun([Day], Role) ->
                    holiday_new_war_order:gm_set_day(Role, Day)
                  end
        }
        ,#gm_cmd{
            cmd = "0点更新"
            ,args = []
            ,desc = "进入一次0点更新"
            ,do = fun([], Role = #role{m_var = MVar}) ->
                    guild_rank:info(zero),
                    NRole = Role#role{m_var = MVar#m_var{last_reset_time = 0, last_reset_day = {0, 0, 0}}},
                    %% var ! update_hour_zero,
                    global_event_listener:loop_daily_zero_hour(sys_env:get(server_type), date:day_of_the_week()),
                    guild:apply(async, all, {guild_handle, zero_update, [null]}),
                    endless_mgr ! send_reward,
                    expedition_mgr ! send_reward,
                    var:reset(NRole, zero_flush)
            end
        }
        ,#gm_cmd{
            cmd = "5点更新"
            ,args = []
            ,desc = "进入一次5点更新"
            ,do = fun([], Role = #role{m_var = MVar, guild_bag = #guild_bag{id = Gid}}) ->
                    NRole = Role#role{m_var = MVar#m_var{last_reset_five = 0}},
                    %% var ! update_hour_zero,
                    global_event_listener:loop_five(sys_env:get(server_type), date:day_of_the_week()),
                    guild_dun_mgr:five_plush_by_gid(Gid),
                    var:reset(NRole, five_flush)
            end
        }
        ,#gm_cmd{
            cmd = "活动0点更新"
            ,args = []
            ,desc = "进入一次活动0点更新"
            ,do = fun([], Role = #role{m_var = MVar}) ->
                    guild_rank:info(zero),
                    NewRole = Role#role{m_var = MVar#m_var{last_reset_time = 0, last_reset_day = {0, 0, 0}}},
                    holiday_mgr:notify(0),
                    var:reset(NewRole, zero_flush)
            end
        }
        ,#gm_cmd{
            cmd = "设注册时间"
            ,args = [
                {int, "年", 2017}
                ,{int, "月", 1}
                ,{int, "日", 1}
                ,{int, "时", 0}
                ,{int, "分", 0}
                ,{int, "秒", 0}
            ]
            ,desc = "修改注册时间"
            ,do = fun([Year, Month, Day, HH, MM, SS], Role) ->
                    NRole = Role#role{reg_time = date:datetime_to_seconds({{Year,Month,Day},{HH,MM,SS}})},
                    util:set_timer('delay_kick_out', 1, {stop, normal, ?T("修改注册时间需重新登录")}),
                    {ok, NRole}
            end
        }
        ,#gm_cmd{
            cmd = "设注册天数"
            ,args = [
                {int, "天", 1}
            ]
            ,desc = "修改注册时间"
            ,do = fun([D], Role) ->
                    NRole = Role#role{reg_time = date:unixtime(zero) - ?day_s(max(0, D-1))},
                    util:set_timer('delay_kick_out', 1, {stop, normal, ?T("修改注册时间需重新登录")}),
                    {ok, NRole}
            end
        }
        ,#gm_cmd{
            cmd = "注册前一天"
            ,args = []
            ,desc = "注册前一天"
            ,do = fun([], Role = #role{reg_time = RegTime, misc = Misc = #role_misc{reg_zero_time = RegZeroTime}}) ->
                    NRole = Role#role{reg_time = RegTime - ?day_s, misc = Misc#role_misc{reg_zero_time = RegZeroTime - ?day_s}},
                    {ok, NewRole} = holiday_role:reload(NRole),
                    {reply, "成功注册前一天", NewRole}
            end
        }
        ,#gm_cmd{
            cmd = "查看注册时间"
            ,args = []
            ,desc = "查看当前角色注册时间"
            ,do = fun([], #role{reg_time = RegTime}) ->
                    {reply, util:fbin("~w", [date:seconds_to_datetime(RegTime)])}
            end
        }
        ,#gm_cmd{
            cmd = "设开服时间"
            ,args = [
                {int, "年", 2015}
                ,{int, "月", 1}
                ,{int, "日", 1}
                ,{int, "时", 0}
                ,{int, "分", 0}
                ,{int, "秒", 0}
            ]
            ,desc = "修改开服时间"
            ,do = fun([Year, Month, Day, HH, MM, SS], _Role) ->
                    case Year >= 2010 of
                        true ->
                            sys_env:save(open_datetime, {{Year,Month,Day},{HH,MM,SS}}),
                            sys_env ! init_time,
                            erlang:send_after(2000, whereis(guild_war_mgr), zero_update),
                            ok;
                        _ ->
                        ok
                    end
            end
        }
        ,#gm_cmd{
            cmd = "设开服天数"
            ,args = [
                {int, "天", 1}
            ]
            ,desc = "修改开服时间"
            ,do = fun([Day], _Role) ->
                    sys_env:save(open_datetime, date:unixtime(zero) - ?day_s(max(0, Day-1))),
                    sys_env ! init_time,
                    %% erlang:send_after(3000, holiday_mgr, {apply, {days_rank_mgr, reload, []}}),
                    erlang:send_after(2000, whereis(guild_war_mgr), zero_update),
                    ok
            end
        }
        ,#gm_cmd{
            cmd = "查看开服时间"
            ,args = []
            ,desc = "查看当前服务器开服时间"
            ,do = fun([], _Role) ->
                    {reply, util:fbin("~w", [date:seconds_to_datetime(sys_env:srv_open_time())])}
            end
        }
        ,#gm_cmd{
            cmd = "查看合服时间"
            ,args = []
            ,desc = "查看当前服务器合服时间"
            ,do = fun([], _Role) ->
                    {reply, util:fbin("~w", [date:seconds_to_datetime(sys_env:get(merge_timestamp))])}
            end
        }
        ,#gm_cmd{
            cmd = "设合服时间"
            ,args = [
                {int, "年", 2015}
                ,{int, "月", 1}
                ,{int, "日", 1}
                ,{int, "时", 0}
                ,{int, "分", 0}
                ,{int, "秒", 0}
            ]
            ,desc = "修改合服时间"
            ,do = fun([Year, Month, Day, HH, MM, SS], _Role) ->
                    sys_env:save(merge_datetime, {{Year, Month, Day}, {HH, MM, SS}}),
                    sys_env ! init_time,
                    ok
            end
        }
        ,#gm_cmd{
            cmd = "设合服天数"
            ,args = [
                {int, "天", 1}
            ]
            ,desc = "修改合服时间"
            ,do = fun([Day], _Role) ->
                    sys_env:save(merge_datetime, date:unixtime(zero) - ?day_s(max(0, Day-1))),
                    sys_env ! init_time,
                    erlang:send_after(2000, whereis(guild_war_mgr), zero_update),
                    ok
            end
        }
        ,#gm_cmd{
            cmd = "合服次数"
            ,args = [
                {int, "idx", 0}
            ]
            ,desc = "合服次数"
            ,do = fun([Idx], _Role) ->
                    sys_env:save(merge_index, Idx),
                    ok
            end
        }

        ,#gm_cmd{
            cmd = "开机器人"
            ,args = [
                {int, "开始编号", 1}
                ,{int, "结束编号", 1}
                ,{atom, "模式", robot}
                ,{atom, "服", self}
            ]
            ,desc = binary_to_list(util:fbin("模式:~w", [catch tester_ai_base:mod()]))
            ,do = fun([Min, Max, _Mod, _Srv], _Role) when Min > Max orelse Max - Min > 2000 ->
                    {reply, "非法参数"};
                ([Min, Max, Mod, Srv], _Role) ->
                    test:t(Srv, Mod, Min, Max),
                    ok
            end
        }
        ,#gm_cmd{
            cmd = "关闭机器人"
            ,args = []
            ,desc = "关闭机器人"
            ,do = fun([], _Role) ->
                    tester:info(all, del),
                    ok
            end
        }
        ,#gm_cmd{
            cmd = "邮件测试"
            ,args = [
                {term, "资产列表", []}
                ,{term, "物品列表", []}
                ,{int, "超时时间(秒)", 86400}
                ,{bin, "标题", <<"邮件测试显示十字情况"/utf8>>}
                ,{bin, "内容", <<"由于您的宗门未达到宗门战报名要求，2级宗门以上，并且当天45级活跃人数超过10人，所以未能报名。请下次加油"/utf8>>}
            ]
            ,desc = "邮件测试"
            ,do = fun([Assets, Items, Timeout, Title, Content], Role) ->
                    mail:send(Role#role.id, #{title=>Title, content=>Content, timeout=>date:unixtime() + Timeout, assets=>Assets, items=>Items, source=>?mail_remark_gm}),
                     ok
            end
        }
        ,#gm_cmd{
            cmd = "公告测试"
            ,args = [
                {int, "类型(1-4)", 2}
                ,{int, "公告编号", 1}
                ,{int, "超时时间(秒)", 86400}
                ,{bin, "标题", <<"公告测试显示十字情况"/utf8>>}
                ,{bin, "概率", <<"这是内容概要说明"/utf8>>}
                ,{bin, "内容", <<"公告您的宗门未达到宗门战报名要求，2级宗门以上，并且当天45级活跃人数超过10人，所以未能报名。请下次加油"/utf8>>}
            ]
            ,desc = "公告测试"
            ,do = fun([Type, Id, Timeout, Title, Summary, Content], _Role) ->
                          ST = date:unixtime(),
                          ET = date:unixtime() + Timeout,
                          Lev = 0,
                          Sort = 0,
                          ChannelNames = [],
                          case Type of
                              1 ->
                                  db:execute("delete from sys_notice_board where type = 1");
                              _ ->
                                  Board = #notice_board{id = Id, type = Type, title = Title, summary = Summary, content = Content, sort = Sort, lev = Lev, start_time = ST, end_time = ET},
                                  ets:insert(notice_board, Board),
                                  notice_board:board(Id)
                          end,
                          db:execute("replace into sys_notice_board (id, type, title, summary, content, sort, lev, start_time, end_time,channel) values(?,?,?,?,?,?,?,?,?,?)", [Id, Type, Title, Summary, Content, Sort, Lev, ST, ET, util:term_to_string(ChannelNames)]),
                          ok
                  end
          }
        ,#gm_cmd{
            cmd = "断线"
            ,args = []
            ,desc = "断开连接进程"
            ,do = fun([], _Role) ->
                    get('@conn_pid') ! {'EXIT', self(), gm_exit},
                    ok
            end
        }

        ,#gm_cmd{
            cmd = "强制下线"
            ,args = []
            ,desc = "强制关闭角色进程"
            ,do = fun([], _Role) ->
                    self() ! {stop, normal, ?T("GM强制下线")},
                    ok
            end
        }
        ,#gm_cmd{
            cmd = "协议监控"
            ,args = [
                {atom, "状态", true}
            ]
            ,desc = "协议请求发送监控 true | false"
            ,do = fun([Debug], _Role) ->
                    get('@conn_pid') ! {debug, Debug},
                    ok
            end
        }
        ,#gm_cmd{
            cmd = "协议请求"
            ,args = [
                {int, "协议号"}
                ,{string, "协议请求附带值 举例=>1,abc", ""}
                ,{int, "发送次数", 1}
            ]
            ,desc = "协议请求消息(服务器端测试使用)"
            ,do = fun([Code, Info, Num], Role) ->
                    case mapping:module(game_server, Code) of
                        {ok, _, object, _Parser, Mod} ->
                            %% 协议请求字符转换
                            Tuple = case util:string_to_term(Info) of
                                {ok, Term} -> Term;
                                _ ->
                                    L = string:tokens(Info, ";"),
                                    Fun = fun(A) ->
                                            case catch list_to_integer(A) of
                                                {'EXIT', _} ->
                                                    case catch list_to_float(A) of
                                                        {'EXIT', _} ->
                                                            case util:string_to_term(A) of
                                                                {ok, Term} when is_list(Term) orelse is_tuple(Term) ->
                                                                    Term;
                                                                _ ->
                                                                    list_to_binary(A)
                                                            end;
                                                        Float ->
                                                            Float
                                                    end;
                                                Int ->
                                                    Int
                                            end
                                    end,
                                    ArgL = lists:map(Fun, L),
                                    list_to_tuple(ArgL)
                            end,
                            [role:rpc(Role#role.pid, Mod, Code, Tuple) || _ <- lists:seq(1, max(1, Num))],
                            ok;
                        _ ->
                            {reply, "非法协议号"}
                    end
            end
        }
        ,#gm_cmd{
            cmd = "协议推送"
            ,args = [
                {int, "协议号"}
                ,{string, "协议请求附带值 举例=>1;abc", ""}
                ,{int, "发送次数", 1}
            ]
            ,desc = "推送请求消息(客户端测试使用)"
            ,do = fun([Code, Info, Max], _Role) ->
                    L = string:tokens(Info, ";"),
                    Fun = fun(A) ->
                            case catch list_to_integer(A) of
                                {'EXIT', _} ->
                                    case catch list_to_float(A) of
                                        {'EXIT', _} ->
                                            case util:string_to_term(A) of
                                                {ok, Term} when is_list(Term) orelse is_tuple(Term) ->
                                                    Term;
                                                _ ->
                                                    A
                                            end;
                                        Float ->
                                            Float
                                    end;
                                Int ->
                                    Int
                            end
                    end,
                    ArgL = lists:map(Fun, L),
                    Tuple = list_to_tuple(ArgL),
                    [sys_conn:pack_send(Code, Tuple) || _ <- lists:seq(1, max(1, Max))],
                    ok
            end
        }
        ,#gm_cmd{
            cmd = "发起战斗"
            ,args = [
                {int, "怪物id"}
                ,{int, "战斗类型", ?COMBAT_TYPE_TEST}
            ]
            ,desc = "发起战斗打怪物"
            ,do = fun([MonId, CombatType], Role) ->
                combat_lib:start_mon_combat(Role, CombatType, MonId, #{}),
                ok
              end
        }
        ,#gm_cmd{
            cmd = "战斗多次"
            ,args = [
                {int, "数量", 1000}
            ]
            ,desc = "战斗多次"
            ,do = fun([Num], Role) ->
                combat_pk:gm_must_pk(Role, Num)
            end
        }
        ,#gm_cmd{
            cmd = "伙伴等级"
            ,args = [
                {int, "伙伴等级"}
            ]
            ,desc = "设伙伴等级，不超过最大等级"
            ,do = fun([Level], Role) ->
                    partner_lib:gm_set_lev(Role, Level)
                  end
        }
        ,#gm_cmd{
            cmd = "伙伴星级"
            ,args = [
                {int, "伙伴bid"}
                ,{int, "伙伴星级"}
            ]
            ,desc = "设伙伴星级，不超过最大等级"
            ,do = fun([Bid, Star], Role) ->
                partner_lib:gm_set_star(Role, Bid, Star)
                  end
        }
        ,#gm_cmd{
            cmd = "一键上阵"
            ,args = [
            ]
            ,desc = "一键上阵"
            ,do = fun([], Role) ->
                formation_lib:gm_on_pos(Role)
                  end
        }
        ,#gm_cmd{
            cmd = "伙伴进阶"
            ,args = [
                {int, "伙伴阶级"}
            ]
            ,desc = "设伙伴突破，不超过最大等级"
            ,do = fun([BreakLev], Role) ->
                partner_lib:gm_break(Role, BreakLev)
                  end
        }
        ,#gm_cmd{
            cmd = "伙伴清空"
            ,args = [
                {int, "伙伴星数", 10}
            ]
            ,desc = "设伙伴突破，不超过最大等级"
            ,do = fun([Star], Role) ->
                partner_lib:gm_delete(Role, Star)
                  end
        }
        ,#gm_cmd{
            cmd = "解锁技能"
            ,args = [
            ]
            ,desc = "一键解锁伙伴所有技能"
            ,do = fun([], Role) ->
                partner:gm_unlock_skill(Role)
                  end
        }
        ,#gm_cmd{
            cmd = "竞技场赛季"
            ,args = [
            ]
            ,desc = "竞技场赛季结算"
            ,do = fun([], _Role) ->
                      arena_mgr:info(season_reward),
                     {reply, "请查看奖励邮件"}
                  end
        }
        ,#gm_cmd{
            cmd = "竞技场下赛季"
            ,args = [
            ]
            ,desc = "竞技场进入下一赛季"
            ,do = fun([], _Role) ->
                      arena_mgr:info(season_end),
                     {reply, "执行成功"}
                  end
        }
        ,#gm_cmd{
            cmd = "竞技场加积分"
            ,args = [
                {int, "积分", 1}
            ]
            ,desc = "竞技场增加积分"
            ,do = fun([AddScore], Role) ->
                        arena:gm(Role, {add_score, AddScore})
                  end
        }
        ,#gm_cmd{
            cmd = "竞技场清空奖励"
            ,args = [
            ]
            ,desc = "竞技场清空奖励"
            ,do = fun([], Role) ->
                arena:gm(Role, {reset_reward})
            end
        }
        ,#gm_cmd{
            cmd = "竞技场清冷却"
            ,args = [
            ]
            ,desc = "竞技场清冷却"
            ,do = fun([], Role) ->
                arena:gm(Role, {reset_cool})
                  end
        }
        ,#gm_cmd{
            cmd = "冠军赛下阶段"
            ,args = [
            ]
            ,desc = "冠军赛下阶段"
            ,do = fun([], _Role) ->
                          arena_champion_mgr:m(),
                          ok
                  end
        }
        ,#gm_cmd{
            cmd = "冠军赛结束"
            ,args = [
            ]
            ,desc = "冠军赛结束"
            ,do = fun([], _Role) ->
                          arena_champion_mgr:info(gm_stop),
                          ok
                  end
        }
        ,#gm_cmd{
            cmd = "冠军赛匹配情况"
            ,args = [
            ]
            ,desc = "冠军赛机器人匹配情况"
            ,do = fun([], _Role) ->
                          arena_champion_mgr:gm_match_robot_info(),
                          ok
                  end
        }
        ,#gm_cmd{
            cmd = "冠军赛竞猜"
            ,args = [
                {atom, "结果", win}
            ]
            ,desc = "冠军赛竞猜结果锁定"
            ,do = fun([Info], _Role) ->
                          arena_champion_mgr:apply({undefined, fun(_, _) -> put(gm_combat_info, Info) end, []}),
                          ok
                  end
        }
        ,#gm_cmd{
            cmd = "巅峰冠军赛竞猜"
            ,args = [
                {atom, "结果", win}
            ]
            ,desc = "冠军赛竞猜结果锁定"
            ,do = fun([Info], _Role) ->
                          arena_peak_champion_mgr:apply({undefined, fun(_, _) -> put(gm_combat_info, Info) end, []}),
                          ok
                  end
        }
        ,#gm_cmd{
            cmd = "跨服冠军赛下阶段"
            ,args = [
            ]
            ,desc = "跨服冠军赛下阶段"
            ,do = fun([], _Role) ->
                cluster_dynamic_group:cast_main(1, arena_cluster_champion_mgr, m, []),
%%                arena_cluster_champion_mgr:m(),
                ok
                  end
        }
        ,#gm_cmd{
            cmd = "跨服冠军赛竞猜"
            ,args = [
                {atom, "结果", win}
            ]
            ,desc = "跨服冠军赛竞猜结果锁定"
            ,do = fun([Info], _Role) ->
                cluster_dynamic_group:cast_main(1, arena_cluster_champion_mgr, apply, [{undefined, fun(_, _) -> put(gm_combat_info, Info) end, []}]),
%%                arena_champion_mgr:apply({undefined, fun(_, _) -> put(gm_combat_info, Info) end, []}),
                ok
                  end
        }
        ,#gm_cmd{
            cmd = "跨服冠军赛重置赛季"
            ,args = [
            ]
            ,desc = "跨服冠军赛重置赛季"
            ,do = fun([], _Role) ->
                cluster_dynamic_group:cast_main(1, arena_cluster_champion_mgr, info, [gm_init_season]),
                ok
                  end
        }
        ,#gm_cmd{
            cmd = "众神战下阶段"
            ,args = [
            ]
            ,desc = "众神战下阶段"
            ,do = fun([], _Role) ->
                          zs_war_mgr:m(),
                          ok
                  end
        }
        ,#gm_cmd{
            cmd = "联盟战下阶段"
            ,args = [
            ]
            ,desc = "联盟战下阶段"
            ,do = fun([], _Role) ->
                c_guild_war_mgr:m(),
                ok
            end
        }
        ,#gm_cmd{
            cmd = "加属性"
            ,args = [
                {int, "攻", 9999999}
                ,{int, "血", 9999999}
                ,{int, "速", 9999999}
                ,{int, "防", 9999999}
                ,{int, "暴", 999999}
            ]
            ,desc = "GM增加属性值"
            ,do = fun([Atk, Hp, Speed, Def, Crit], Role = #role{misc = Misc}) ->
                          Role1 = Role#role{misc = Misc#role_misc{gm_attr = [{atk,Atk},{hp_max,Hp},{speed,Speed},{def,Def},{crit_rate,Crit}]}},
                          {ok, partner_lib:ref_formation_attr(Role1, 0)}
                  end
        }
        ,#gm_cmd{
            cmd = "win"
            ,args = [
                {int, "战斗类型", 0}
            ]
            ,desc = "战斗胜利"
            ,do = fun([0], #role{combat_pid = Pid, id = Rid}) when is_pid(Pid) -> Pid ! {win, Rid}, ok;
                      ([CombatType], Role) -> 
                          case combat_lib:combat_pid(Role, CombatType) of
                              {CombatType, CombatPid} -> CombatPid ! {win, Role#role.id};
                              _ -> ok 
                          end,
                          ok
                  end
        }
        ,#gm_cmd{
            cmd = "lose"
            ,args = [
                {int, "战斗类型", 0}
            ]
            ,desc = "战斗失败"
            ,do = fun([0], #role{combat_pid = Pid, id = Rid}) when is_pid(Pid) -> Pid ! {lose, Rid}, ok;
                ([CombatType], Role) -> 
                          case combat_lib:combat_pid(Role, CombatType) of
                              {CombatType, CombatPid} -> CombatPid ! {lose, Role#role.id};
                              _ -> ok 
                          end,
                          ok
                  end
        }
        ,#gm_cmd{
            cmd = "无CD"
            ,args = [
                {int, "有没有技能CD", 1}
            ]
            ,desc = "设置战斗中没有技能CD"
            ,do = fun([IsNoCd], #role{combat_pid = Pid}) when is_pid(Pid) -> combat:gm_set_no_cd(Pid, IsNoCd), ok;
                (_, #role{}) -> ok
                end
        }
        ,#gm_cmd{
            cmd = "战斗掉落"
            ,args = [
                {int, "单位ID"}
            ]
            ,desc = "战斗掉落测试"
            ,do = fun([MonId], Role = #role{id = RoleId, career = Career, lev = Lev}) ->
                  Winner = #fight_object{master_id = RoleId, career = Career, lev = Lev, object_type = ?FIGHT_TYPE_ROLE},
                  case drop_lib:combat_drop(#combat{ext_args = [{unit, {0,0,MonId}}], attack_list = [Winner]}, a_win) of
                      [{_, Items}] ->
                          {ok, NRole, _} = drop_lib:gain_combat_drop(Role, #combat{}, 0, [], Items),
                          {ok, NRole};
                      _ ->
                          {reply, "没有掉落"}
                  end
            end
        }
        ,#gm_cmd{
            cmd = "掉落"
            ,args = [
                {int, "掉落ID"}
                ,{int, "次数", 1}
            ]
            ,desc = "掉落测试"
            ,do = fun([DropId, Num], Role) ->
                   Role2 = drop_lib:gm_drop(Role, DropId, Num),
                   {ok, Role2}
            end
        }
        ,#gm_cmd{
            cmd = "怪物掉落"
            ,args = [
                {int, "怪物ID"}
                ,{int, "次数", 1}
            ]
            ,desc = "怪物掉落测试"
            ,do = fun([MonId, Num], Role) ->
                   Role2 = drop_lib:gm_drop_mon(Role, MonId, Num),
                   {ok, Role2}
            end
        }
        ,#gm_cmd{
            cmd = "打自己"
            ,args = [
                {int, "战斗类型", ?COMBAT_TYPE_TEST}
            ]
            ,desc = "打自己"
            ,do = fun([CombatType], Role) ->
                    combat_lib:start_pk_with_myself(Role, CombatType),
                    ok
                  end
        }
        ,#gm_cmd{
            cmd = "护送双倍"
            ,args = [
            ]
            ,desc = "护送双倍检查"
            ,do = fun([], _Role) ->
                      escort_mgr:info(double_time),
                      ok
                  end
        }
        ,#gm_cmd{
            cmd = "PK"
            ,args = [
                {bin, "目标名"}
                ,{int, "目标是否进战斗", 0}
            ]
            ,desc = "PK指定目标"
            ,do = fun([TarName, Mode], Role) ->
                    combat_pk:pk_target(Role, TarName, Mode)
                  end
        }
        ,#gm_cmd{
            cmd = "观战"
            ,args = [
                {int, "战斗类型", ?COMBAT_TYPE_TEST}
            ]
            ,desc = "根据类型观看自己相关战斗"
            ,do = fun([CombatType], Role = #role{play_speed = Speed, combat_type_list = CombatTypeList, id = RoleId, pid = RolePid, link = #link{conn_pid = ConnPid}, misc = Misc}) ->
                    case lists:keyfind(CombatType, 1, CombatTypeList) of 
                        {_, CombatPid} ->
                            combat:quit_watch_combat(Role),
                            combat:watch_combat(CombatPid, RoleId, RolePid, ConnPid, Speed),
                            {ok, Role#role{combat_pid = 0, misc = Misc#role_misc{combat_watch_pid = 0}}};
                        _ ->
                            {reply, "相关战斗不存在"}
                    end
                  end
        }
        ,#gm_cmd{
            cmd = "充值"
            ,args = [
                {int,  "人民币", 1000}
                ,{int,  "ID", 0}
            ]
            ,desc = "充值指定钻石"
            ,do = fun([Money,Bid], #role{id = {Rid, SrvId}, account = Account, name = Name, channel = Channel}) ->
                    Sn = list_to_binary(lists:concat([gm_, date:unixtime(ms) * 100000000, Rid])),
                    _Ret = db:execute("insert into mod_charge(sn, category, currency_type, status, gold, money, package_id, account, rid, srv_id, name, channel, pay_channel, ctime) values(?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)", [Sn, 3, "CNY", 0, 0, max(1,Money), Bid, Account, Rid, SrvId, Name, Channel, "GM", date:unixtime()]),
                    charge:notice(Rid, SrvId, Sn),
                    ok
            end
        }
        ,#gm_cmd{
            cmd = "小数充值"
            ,args = [
                {float,  "人民币", 1000}
                ,{int,  "ID", 0}
            ]
            ,desc = "充值指定钻石"
            ,do = fun([Money,Bid], #role{id = {Rid, SrvId}, account = Account, name = Name, channel = Channel}) ->
                Sn = list_to_binary(lists:concat([gm_, date:unixtime(ms) * 100000000, Rid])),
                _Ret = db:execute("insert into mod_charge(sn, category, currency_type, status, gold, money, package_id, account, rid, srv_id, name, channel, pay_channel, ctime) values(?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)", [Sn, 3, "CNY", 0, 0, Money, Bid, Account, Rid, SrvId, Name, Channel, "GM", date:unixtime()]),
                charge:notice(Rid, SrvId, Sn),
                ok
                  end
        }
        ,#gm_cmd{
            cmd = "设VIP等级"
            ,args = [
                {int, "值", 1}
            ]
            ,desc = "设置角色VIP等级"
            ,do = fun([Val], Role = #role{m_vip = MVip}) ->
                    case Val > 15 of
                        true -> {ok, Role};
                        false ->
                            NewRole = Role#role{m_vip = MVip#m_vip{lev = Val}},
                            role_lib:push_base_info(NewRole),
                            {ok, NewRole}
                    end
            end
        }
        ,#gm_cmd{
            cmd = "发送周报邮件"
            ,args = [
            ]
            ,desc = "发送周报邮件"
            ,do = fun([], Role) ->
                role_weekly_lib:gm_send_weekly_mail(Role),
                ok
                  end
        }
        ,#gm_cmd{
            cmd = "加buff"
            ,args = [
                {int, "值", 1}
            ]
            ,desc = "加战斗外buff"
            ,do = fun([Val], Role) ->
                    role_buff:add_buff(Role, Val)
                  end
        }
        ,#gm_cmd{
            cmd = "剧情副本全开"
            ,args = [
                {int, "难度", 1}
            ]
            ,desc = "剧情副本全开"
            ,do = fun([Mode], Role) ->
                   dungeon:gm(Role, {open_all, Mode})
            end
        }
        ,#gm_cmd{
            cmd = "剧情章节通关"
            ,args = [
                {int, "关卡", 0}
            ]
            ,desc = "剧情本难度本章节全部通关"
            ,do = fun([DunId], Role) ->
                   case DunId > 0 of 
                       true ->
                           dungeon:gm(Role, {open_to, DunId});
                       _ ->
                           dungeon:gm(Role, {chapter_open}) 
                   end
            end
        }
        ,#gm_cmd{
            cmd = "剧情关卡冷却"
            ,args = [
            ]
            ,desc = "剧情关卡冷却跳过"
            ,do = fun([], Role) ->
                   dungeon:gm(Role, {skip_cool_time})
            end
        }
        ,#gm_cmd{
            cmd = "副本下一关"
            ,args = [
            ]
            ,desc = "剧情副本跳到下一关卡"
            ,do = fun([], Role) ->
                   dungeon:gm(Role, {next})
            end
        }
        ,#gm_cmd{
            cmd = "特惠礼包"
            ,args = [{int, "商品ID"}]
            ,desc = "特惠礼包刷新"
            ,do = fun([EId], Role = #role{m_exchange = MExchange = #m_shop{expire_list = List}}) ->
                    case lists:keyfind(EId, #exchange_expire_gift.eid, List) of
                        Gift = #exchange_expire_gift{timeout = Timeout} ->
                            NTimeout = Timeout - ?day_s,
                            NewRole =
                            case NTimeout > 0 of
                                true ->
                                    NewGift = Gift#exchange_expire_gift{timeout = NTimeout, reward_time = 0},
                                    NewList = lists:keystore(EId, #exchange_expire_gift.eid, List, NewGift),
                                    NewMexchange = MExchange#m_shop{expire_list = NewList},
                                    NRole = Role#role{m_exchange = NewMexchange},
                                    exchange_gift:zero_flush(NRole);
                                false ->
                                    {ok, NRole} = exchange_gift:del_expire_gift(Role, EId),
                                    NRole
                            end,
                            {reply, "特惠礼包刷新成功", NewRole};
                        _ ->
                            {reply, "特惠礼包刷新失败"}
                    end
            end
        }
        ,#gm_cmd{
            cmd = "播放剧情"
            ,args = [
                {int, "剧情ID"}
                ,{int, "第几步", 1}
            ]
            ,desc = "播放指定剧情"
            ,do = fun([Id, Step], Role) ->
                    case drama:gm_play(Role, Id, Step) of
                        {ok, NewRole} ->
                            {ok, NewRole};
                        {false, Msg} ->
                            {reply, Msg};
                        _ ->
                            {reply, "无法播放该剧情"}
                    end
                  end
        }
        ,#gm_cmd{
            cmd = "跳过所有剧情"
            ,args = [
            ]
            ,desc = "跳过所有剧情"
            ,do = fun([], Role) ->
                     NewRole = drama:gm_skip_all(Role),
                     {reply, "成功跳过所有剧情", NewRole}
                  end
        }
        ,#gm_cmd{
            cmd = "跳过新手剧情"
            ,args = [
            ]
            ,desc = "跳过新手剧情"
            ,do = fun([], Role) ->
                     NewRole = drama:gm_skip(Role, 20000),
                     {reply, "成功跳过新手剧情", NewRole}
                  end
        }
        ,#gm_cmd{
            cmd = "资产兑换"
            ,args = [
                {int, "类型", 1}
            ]
            ,desc = "资产兑换"
            ,do = fun([Type], Role) ->
                  role:redirect(Role, 20701, {Type}),
                  ok
                  end
        }
        ,#gm_cmd{
            cmd = "联盟维护"
            ,args = [
            ]
            ,desc = "联盟维护"
            ,do = fun([], _Role) ->
                  guild:apply(async, all, {100, 2000, {guild_handle, maintain, []}}),
                  ok
            end
        }
        ,#gm_cmd{
            cmd = "联盟成员在线"
            ,args = [
                {int, "时间", 1}
            ]
            ,desc = "设置成员在线时间"
            ,do = fun([T], _Role) ->
                  Time = date:unixtime() - T,
                  guild:apply(async, all, {fun(G = #guild{members = ML}) -> {ok, G#guild{members = [M#guild_member{login_time = Time} || M <- ML]}} end}),
                  ok
            end
        }
        ,#gm_cmd{
            cmd = "清退联盟时间"
            ,args = [
            ]
            ,desc = "清空退出联盟时间"
            ,do = fun([], Role = #role{guild_bag = GuildBag}) ->
                 {ok, Role#role{guild_bag = GuildBag#guild_bag{quit_time = 0}}}
            end
        }
        ,#gm_cmd{
            cmd = "加联盟经验"
            ,args = [
                {int, "经验值", 100}
            ]
            ,desc = "加联盟经验"
            ,do = fun([Exp], _Role = #role{id = RoleId, pid = RolePid, guild_bag = #guild_bag{pid = GPid}}) when is_pid(GPid) ->
                guild:apply(async, GPid, {guild_handle, apply_donate, [{gm, RoleId, RolePid, 1, Exp, 1}]}),
                ok;
                (_, _Role) -> ok
            end
        }
        ,#gm_cmd{
            cmd = "加联盟活跃经验"
            ,args = [
                {int, "经验值", 100}
            ]
            ,desc = "加联盟活跃经验"
            ,do = fun([Exp], Role) ->
                guild_quest:gm(Role, {add_exp, Exp})
            end
        }
        ,#gm_cmd{
            cmd = "炼金场红点"
            ,args = [
            ]
            ,desc = "炼金场红点"
            ,do = fun([], Role) ->
                      {ok, NewRole} = trade:gm_point(Role),
                      {reply, "炼金场红点", NewRole}
                  end
        }
        ,#gm_cmd{
            cmd = "接受任务"
            ,args = [
                {int, "任务Id", 1}
            ]
            ,desc = "接受任务"
            ,do = fun([QuestId], Role) ->
                    case quest_data:get(QuestId) of
                        QuestData = #quest_data{} ->
                            case quest:accept_handle([accept, fire], Role, QuestData, QuestId) of
                                {ok, NewRole} -> {reply, "成功接受任务", NewRole};
                                {false, Msg} -> {reply, Msg};
                                _ -> {reply, "无法接受任务"}
                            end;
                        _ ->
                            {false, "此任务不存在"}
                    end
                  end
        }
        ,#gm_cmd{
            cmd = "放弃任务"
            ,args = [
                {int, "任务Id", 1}
            ]
            ,desc = "放弃任务"
            ,do = fun([QuestId], Role = #role{m_quest = #m_quest{quest = Quests}}) ->
                    case quest_data:get(QuestId) of
                        QuestData = #quest_data{} ->
                            case lists:keyfind(QuestId, #quest.id, Quests) of
                                Quest = #quest{}->
                                    case quest:commit_handle([finish, del_quest, flush, giveup_fire], Role, Quest, QuestData, []) of
                                        {ok, NewRole} -> {reply, "成功放弃任务", NewRole};
                                        {false, Msg} -> {reply, Msg};
                                        _ -> {reply, "无法放弃任务"}
                                    end;
                                _ ->
                                    {reply, "你并未接受此任务，无法放弃"}
                            end;
                        _ ->
                            {false, "此任务不存在"}
                    end
                  end
        }
       ,#gm_cmd{
            cmd = "删除任务"
            ,args = [
                {int, "任务Id", 1}
            ]
            ,desc = "删除任务"
            ,do = fun([QuestId], Role = #role{m_quest = #m_quest{quest = Quests}}) ->
                    case quest_data:get(QuestId) of
                        QuestData = #quest_data{} ->
                            case lists:keyfind(QuestId, #quest.id, Quests) of
                                Quest = #quest{}->
                                    case quest:commit_handle([del_quest, flush], Role, Quest, QuestData, []) of
                                        {ok, NewRole} -> {reply, "成功删除任务", NewRole};
                                        {false, Msg} -> {reply, Msg};
                                        _ -> {reply, "无法删除任务"}
                                    end;
                                _ ->
                                    {reply, "你并未接受此任务，无法删除"}
                            end;
                        _ ->
                            {false, "此任务不存在"}
                    end
                  end
        }
        ,#gm_cmd{
            cmd = "删除任务组"
            ,args = [
                {int, "任务组Id", 1}
            ]
            ,desc = "删除任务组"
            ,do = fun([GroupId], Role = #role{}) ->
                    List = quest_data:group(GroupId),
                    {ok, NRole} = quest:apply_del_quest(Role, List),
                    NewRole = quest:flush(NRole, push),
                    {reply, "成功删除任务组", NewRole}
                  end
        }
        ,#gm_cmd{
            cmd = "完成任务"
            ,args = [
                {int, "任务Id", 1}
            ]
            ,desc = "完成任务"
            ,do = fun([QuestId], Role = #role{m_quest = MQuest = #m_quest{quest = Quests, finished = Finished}}) ->
                    case quest_data:get(QuestId) of
                        QuestData = #quest_data{} ->
                            case lists:keyfind(QuestId, #quest.id, Quests) of
                                Quest = #quest{}->
                                    Steps = [reward, finish, del_quest, fire, special_fire, flush],
                                    case quest:commit_handle(Steps, Role, Quest, QuestData, []) of
                                        {ok, NewRole} -> {reply, "成功提交任务", NewRole};
                                        {false, Msg} -> {reply, Msg};
                                        _ -> {reply, "无法提交任务"}
                                    end;
                                _ ->
                                    NewMQuest = MQuest#m_quest{finished = [QuestId | lists:delete(QuestId, Finished)]},
                                    NewRole = Role#role{m_quest = NewMQuest},
                                    {reply, "成功提交任务", NewRole}
                            end;
                        _ ->
                            {false, "此任务不存在"}
                    end
                  end
        }
        ,#gm_cmd{
              cmd = "接受成就"
             ,args = [
                  {int, "成就Id", 1}
             ]
             ,desc = "接受成就"
             ,do = fun([QuestId], Role) ->
                           case feat:gm_accept(Role, QuestId) of
                               {ok, NewRole} -> {reply, "成功接受成就", NewRole};
                               {false, Msg} -> {reply, Msg}
                           end
                   end
        }
        ,#gm_cmd{
              cmd = "删除成就"
             ,args = [
                  {int, "成就Id", 1}
             ]
             ,desc = "删除成就"
             ,do = fun([QuestId], Role) ->
                           {ok, NewRole} = feat:gm_del(Role, QuestId),
                           {reply, "成功删除成就", NewRole}
                   end
        },#gm_cmd{
              cmd = "删除成就"
             ,args = [
                  {int, "成就Id", 1}
             ]
             ,desc = "删除成就"
             ,do = fun([QuestId], Role) ->
                           {ok, NewRole} = feat:gm_del(Role, QuestId),
                           {reply, "成功删除成就", NewRole}
                   end
        }
        ,#gm_cmd{
              cmd = "个人空间成就完成"
             ,args = [
                  {int, "成就Id", 90090}
             ]
             ,desc = "个人空间成就完成"
             ,do = fun([QuestId], Role) ->
                           room_feat:gm_finish(Role, QuestId),
                           {reply, "成功完成成就"}
                   end
        }
        ,#gm_cmd{
            cmd = "激活头像框"
            ,args = [
                {int, "头像框基础Id", 1}
            ]
            ,desc = "激活头像框"
            ,do = fun([BaseId], Role) ->
                    case avatar:gm_activate(Role, #{base_id => BaseId}) of
                        {ok, NewRole} ->
                            {reply, "成功激活头像框", NewRole};
                        {false, Msg} ->
                            {reply, Msg}
                    end
                  end
        }
        ,#gm_cmd{
            cmd = "删除头像框"
            ,args = [
                {int, "头像框基础Id", 1}
            ]
            ,desc = "删除头像框"
            ,do = fun([BaseId], Role) ->
                    case avatar:del(Role, BaseId) of
                        {ok, NewRole} ->
                            {reply, "成功删除头像框", NewRole};
                        {false, Msg} ->
                            {reply, Msg}
                    end
                  end
        }
        ,#gm_cmd{
            cmd = "激活聊天框"
            ,args = [
                {int, "聊天框基础Id", 1}
            ]
            ,desc = "激活聊天框"
            ,do = fun([BaseId], Role) ->
                    case say_frame:gm_activate(Role, #{base_id => BaseId}) of
                        {ok, NewRole} ->
                            {reply, "成功激活聊天框", NewRole};
                        {false, Msg} ->
                            {reply, Msg}
                    end
                  end
        }
        ,#gm_cmd{
            cmd = "删除聊天框"
            ,args = [
                {int, "聊天框基础Id", 1}
            ]
            ,desc = "删除聊天框"
            ,do = fun([BaseId], Role) ->
                    case say_frame:del(Role, BaseId) of
                        {ok, NewRole} ->
                            {reply, "成功删除聊天框", NewRole};
                        {false, Msg} ->
                            {reply, Msg}
                    end
                  end
             }
        ,#gm_cmd{
            cmd = "激活称号"
            ,args = [
                 {int, "称号基础Id", 1}
            ]
            ,desc = "激活称号"
            ,do = fun([BaseId], Role) ->
                    case honor:gm_activate(Role, #{base_id => BaseId}) of
                        {ok, NewRole} ->
                            {reply, "成功激活称号", NewRole};
                        {false, Msg} ->
                            {reply, Msg}
                    end
            end
        }
        ,#gm_cmd{
            cmd = "删除称号"
            ,args = [
                  {int, "称号基础Id", 1}
            ]
            ,desc = "删除称号"
            ,do = fun([BaseId], Role) ->
                    case honor:del(Role, BaseId) of
                        {ok, NewRole} ->
                            {reply, "成功删除称号", NewRole};
                        {false, Msg} ->
                            {reply, Msg}
                    end
            end
        }
        ,#gm_cmd{
            cmd = "领取首充礼包"
            ,args = [
            ]
            ,desc = "领取首充礼包"
            ,do = fun([], Role) ->
                    case charge_misc:gm_reward(Role) of
                        {false, Msg} ->
                            {reply, Msg};
                        {ok, NewRole} ->
                            {reply, "成功领取首充礼包", NewRole}
                    end
                  end
        }
        ,#gm_cmd{
            cmd = "加跨服进程值"
            ,args = [
                {int, "进程值", 1}
            ]
            ,desc = ""
            ,do = fun([Val], _Role) ->
                    group_control_mgr:gm_add_process_val(Val),
                    ok
                  end
        }
        ,#gm_cmd{
            cmd = "清空跨服进程值"
            ,args = [
            ]
            ,desc = ""
            ,do = fun([], _Role) ->
                    group_control_mgr:gm_clean_process(),
                    ok
                  end
        }
        ,#gm_cmd{
            cmd = "清空神器背包"
            ,args = [
            ]
            ,desc = ""
            ,do = fun([], Role) ->
                    NewRole = partner_awaken:gm_clear(Role),
                    {reply, "神器背包已清空", NewRole}
                  end
        }
        ,#gm_cmd{
            cmd = "加伙伴"
            ,args = [
                 {int, "伙伴id", 10001}
            ]
            ,desc = ""
            ,do = fun([Id], Role) ->
                        case partner:add_partners(Role, Id, gm) of
                            {false, Msg} ->
                                {false, Msg};
                            NRole ->
                                {ok, NRole}
                        end
                  end
        }
        ,#gm_cmd{
            cmd = "binary"
            ,args = [
            ]
            ,desc = ""
            ,do = fun([], Role) ->
                          ?INFO("acc:~w", [byte_size(Role#role.account)]),
                          ?INFO("name:~w", [byte_size(Role#role.name)]),
                          ?INFO("acc:~w", [binary:referenced_byte_size(Role#role.account)]),
                          ?INFO("name:~w", [binary:referenced_byte_size(Role#role.name)]),
                          ok
                  end
        }
        ,#gm_cmd{
          cmd = "重置召唤"
         ,args = [
                  {int, "卡池Id", 100}
                 ]
         ,desc = "重置召唤数据"
         ,do = fun([GroupId], Role) ->
                  case recruit:gm_reset_group(Role, GroupId) of
                      {ok, NewRole} -> {reply, "重置召唤成功", NewRole};
                      {false, Msg} -> {reply, Msg}
                  end
               end
         }
        ,#gm_cmd{
            cmd = "重置高级召唤"
            ,args = [
                {int, "卡池Id", 1000}
            ]
            ,desc = "重置召唤数据"
            ,do = fun([GroupId], Role) ->
                case recruit_high:gm_reset_group(Role, GroupId) of
                    {ok, NewRole} -> {reply, "重置召唤成功", NewRole};
                    {false, Msg} -> {reply, Msg}
                end
                  end
        }
        ,#gm_cmd{
            cmd = "刷新BOSS"
            ,args = [
                {int, "BOSSID"}
            ]
            ,desc = "刷新指定BOSS"
            ,do = fun([BossId], Role) ->
                  world_boss:gm(Role, {ref_boss, BossId}) 
            end
        }
        ,#gm_cmd{
            cmd = "BOSS伤害"
            ,args = [
                {int, "BOSSID"}
                ,{int, "伤害值", 1}
            ]
            ,desc = "指定BOSS伤害值"
            ,do = fun([BossId, Hurt], Role) ->
                  world_boss:gm(Role, {boss_hurt, BossId, Hurt}) 
            end
        }
        ,#gm_cmd{
            cmd = "阵法全开"
            ,args = [
            ]
            ,desc = ""
            ,do = fun([], Role) ->
                    {ok, formation_lib:gm_open_all(Role)}
                  end
        }
        ,#gm_cmd{
            cmd = "冒险全通关"
            ,args = [
            ]
            ,desc = ""
            ,do = fun([], Role) ->
                    adventure:gm(Role, {pass_all})
             end
        }
        ,#gm_cmd{
            cmd = "冒险事件"
            ,args = [
                {int, "事件编号"}
            ]
            ,desc = "冒险事件号"
            ,do = fun([EvtId], Role) ->
                    adventure:gm(Role, {set_evt, EvtId})
             end
        }
        ,#gm_cmd{
            cmd = "冒险层"
            ,args = [
                {int, "层号", 1}
            ]
            ,desc = "冒险层"
            ,do = fun([N], Role) ->
                    adventure:gm(Role, {set_floor, N})
             end
        }
        ,#gm_cmd{
            cmd = "冒险重置"
            ,args = [
            ]
            ,desc = "冒险结束重置"
            ,do = fun([], Role) ->
                    adventure:gm(Role, {reset})
             end
        }
        ,#gm_cmd{
            cmd = "冒险自身重置"
            ,args = [
            ]
            ,desc = "冒险结束重置"
            ,do = fun([], Role) ->
                adventure:gm(Role, {reset_mine})
            end
        }
        ,#gm_cmd{
            cmd = "重置等级礼包"
            ,args = []
            ,desc = "重置等级礼包"
            ,do = fun([], Role) ->
                     {ok, NRole} = lev_gift:gm_reset(Role),
                     {reply, "成功重置等级礼包", NRole}
            end
        }
        ,#gm_cmd{
            cmd = "重置战力礼包"
            ,args = []
            ,desc = "重置战力礼包"
            ,do = fun([], Role) ->
                     {ok, NRole} = power_gift:gm_reset(Role),
                     {reply, "成功重置战力礼包", NRole}
            end
        }
        ,#gm_cmd{
          cmd = "月卡天数"
         ,args = [
              {int, "月卡id", ?charge_id_month_card1}
              ,{int, "天数", 1}
              ,{int, "已领取", 1}
              ,{int, "当前状态", 1}
         ]
         ,desc = "设置月卡天数"
         ,do = fun([CardId, Day, GainNum, Status], Role) ->
                       case month_card:gm_day(Role, CardId, Day, GainNum, Status) of
                           {ok, NewRole} ->
                               {reply, util:fbin("月卡[Id:~w]天数[day:~w]设置成功", [CardId, Day]), NewRole};
                           {false, Msg} ->
                               {reply, Msg}
                       end
               end
         }
        ,#gm_cmd{
            cmd = "基金天数"
            ,args = [
                {int, "基金id", 101}
                ,{int, "天数", 1}
                ,{int, "已领取", 1}
                ,{int, "当前状态", 1}
            ]
            ,desc = "设置基金天数"
            ,do = fun([CardId, Day, GainNum, Status], Role) ->
                case month_fund:gm_day(Role, CardId, Day, GainNum, Status) of
                    {ok, NewRole} ->
                        {reply, util:fbin("基金[Id:~w]天数[day:~w]设置成功", [CardId, Day]), NewRole};
                    {false, Msg} ->
                        {reply, Msg}
                end
                  end
        }
         ,#gm_cmd{
          cmd = "签到天数"
         ,args = [{int, "天数", 1}]
         ,desc = "设签到天数"
         ,do = fun([Day], Role) ->
                   {ok, NRole} = checkin:gm_day(Role, Day),
                   {reply, util:fbin("成功设签到天数:~w", [Day]), NRole}
               end
         }
        ,#gm_cmd{
            cmd = "金币市场刷新"
            ,args = []
            ,desc = "金币市场刷新"
            ,do = fun([], _Role) ->
                Reply = market_tests:gm_gold_refresh(),
                {reply, Reply}
            end
        }
        ,#gm_cmd{
            cmd = "金币市场重载"
            ,args = []
            ,desc = "金币市场重载"
            ,do = fun([], _Role) ->
                market_gold:reload(),
                ok
            end
        }
        ,#gm_cmd{
            cmd = "银币市场刷新"
            ,args = []
            ,desc = "银币市场刷新"
            ,do = fun([], _Role) ->
                Reply = market_tests:gm_silver_reset(),
                {reply, Reply}
            end
        }
        ,#gm_cmd{
            cmd = "银币市场重载"
            ,args = []
            ,desc = "银币市场重载"
            ,do = fun([], _Role) ->
                market_silver:reload(),
                ok
            end
        }
        ,#gm_cmd{
            cmd = "星命塔全开"
            ,args = [
                {int, "层数", 10}
            ]
            ,desc = ""
            ,do = fun([Tower], Role) ->
                {ok, star_tower:gm_open(Role, Tower)}
            end
        }
        ,#gm_cmd{
            cmd = "重置召唤福利"
            ,args = [
            ]
            ,desc = ""
            ,do = fun([], Role) ->
                {ok, recruit_award:gm_ref(Role)}
            end
        }
        ,#gm_cmd{
            cmd = "重置活动转盘"
            ,args = [
            ]
            ,desc = ""
            ,do = fun([], Role) ->
                {ok, holiday_dial2:gm_ref(Role)}
                  end
        }
        ,#gm_cmd{
          cmd = "重置联盟技能"
         ,args = [
             {int, "英雄职业", 0}
         ]
         ,desc = "重置联盟技能，0表示重置全部"
         ,do = fun([Career], Role) ->
                   case guild_skill:gm_reset(Role, Career) of
                       {ok, NewRole} ->
                           {reply, "成功重置联盟技能", NewRole};
                       {false, Msg} ->
                           {reply, Msg}
                   end
               end
        }
        ,#gm_cmd{
          cmd = "设联盟技能"
         ,args = [
             {int, "英雄职业", 3}
         ]
         ,desc = "设联盟技能"
         ,do = fun([Career], Role) ->
                  case guild_skill:gm_set(Role, Career) of
                      {ok, NewRole} ->
                          {reply, "成功设置联盟技能", NewRole};
                      {false, Msg} ->
                          {reply, Msg}
                  end
               end
        }
        ,#gm_cmd{
            cmd = "联盟副本击杀boss"
            ,args = [
                {int, "BOSSID"}
            ]
            ,desc = ""
            ,do = fun([BossId], Role) ->
                {ok, guild_dun_lib:gm_kill(Role, BossId)}
            end
        }
        ,#gm_cmd{
            cmd = "联盟副本清buff"
            ,args = [
            ]
            ,desc = ""
            ,do = fun([], Role) ->
                guild_dun:gm_ref_buff(Role),
                {reply, "成功重置buff"}
            end
        }

        ,#gm_cmd{
            cmd = "重置七天排行"
            ,args = [
            ]
            ,desc = "重置七天排行"
            ,do = fun([], _Role) ->
                days_rank_mgr:gm_del(0),
                {reply, "成功重置七天排行"}
            end
        }
        ,#gm_cmd{
          cmd = "远航订单重置"
         ,args = []
         ,desc = "联盟远航订单重置"
         ,do = fun([], Role) ->
             {ok, NewRole} = guild_shipping:gm_reset(Role),
             {reply, "成功重置订单", NewRole}
         end
        }
        ,#gm_cmd{
            cmd = "远航订单可领取"
            ,args = []
            ,desc = "远航订单可领取"
            ,do = fun([], Role) ->
                NewRole = shipping:gm_reward(Role),
                {ok, NewRole}
                  end
        }
        ,#gm_cmd{
          cmd = "传闻测试"
         ,args = [{string, "传闻测试"}]
         ,desc = "传闻测试"
         ,do = fun([Msg], _Role) ->
             notice:broadcast(rumor_left_top, util:fbin("~ts", [Msg])),
             ok
         end
        }
        ,#gm_cmd{
            cmd = "远航订单刷新"
            ,args = []
            ,desc = "联盟远航订单刷新"
            ,do = fun([], Role) ->
                {ok, NewRole} = guild_shipping:gm_ref(Role),
                {reply, "成功刷新订单", NewRole}
            end
        }
        ,#gm_cmd{
            cmd = "七天排行提醒"
            ,args = [
                {int, "排行ID", 1}
            ]
            ,desc = "七天排行提醒"
            ,do = fun([Id], _Role) ->
                days_rank_mgr:early_warn(Id),
                {reply, "成功七天排行提醒"}
            end
        }
        ,#gm_cmd{
            cmd = "快速作战buff清除"
            ,args = [
            ]
            ,desc = "快速作战buff清除"
            ,do = fun([], Role = #role{m_dungeon = MDungeon}) ->
                NRole = Role#role{m_dungeon = MDungeon#m_dungeon{buff_list = []}},
                dungeon:push_buff(NRole),
                {reply, "清除buff成功", NRole}
             end
        }
        ,#gm_cmd{
            cmd = "设挂机时间"
            ,args = [
                {int, "时间", 86400}
            ]
            ,desc = "设置副本挂机时间"
            ,do = fun([Time], Role) ->
                  dungeon:gm(Role, {set_hook_time, Time})
             end
        }
        ,#gm_cmd{
            cmd = "快速作战buff增加"
            ,args = [
            ]
            ,desc = "快速作战buff增加"
            ,do = fun([], Role) ->
                NRole = dungeon:add_buff(Role),
                dungeon:push_buff(NRole),
                {reply, "增加buff成功", NRole}
                  end
        }
        ,#gm_cmd{
            cmd = "神殿重置"
            ,args = [
            ]
            ,desc = "重新初始化神殿信息"
            ,do = fun([], _Role) ->
                  primus_mgr:info(gm_reset),
                  ok
            end
        }
        ,#gm_cmd{
            cmd = "设无尽关卡"
            ,args = [
                {int, "关卡ID", 1}
            ]
            ,desc = "无尽试炼关卡"
            ,do = fun([Id], Role) ->
                endless:gm(Role, Id)
            end
        }
        ,#gm_cmd{
            cmd = "无尽重新选择"
            ,args = []
            ,desc = "无尽重新选择"
            ,do = fun([], Role) ->
                endless:gm_reset(Role)
                  end
        }
        ,#gm_cmd{
            cmd = "设星命等级"
            ,args = [
                {int, "套装ID", 1},
                {int, "等级", 1}
            ]
            ,desc = "设星命等级"
            ,do = fun([SetId, Lev], Role) ->
                case star:gm_set_lev(Role, SetId, Lev) of
                    {ok, NewRole} -> {reply, "设星命等级成功", NewRole};
                    {false, Msg} -> {reply, Msg}
                end
              end
        }
        ,#gm_cmd{
            cmd = "无尽关卡奖励"
            ,args = [
            ]
            ,desc = "无尽关卡奖励"
            ,do = fun([], _Role) ->
                endless_mgr:gm(),
                ok
            end
        }
        ,#gm_cmd{
            cmd = "无尽排行奖励"
            ,args = [
                {int, "类型", 1},
                {int, "名次", 1}
            ]
            ,desc = "无尽排行奖励"
            ,do = fun([Type, Idx], Role) ->
                endless:gm_rank(Role, Type, Idx),
             ok
                  end
        }
        ,#gm_cmd{
            cmd = "无尽合服结算"
            ,args = [
            ]
            ,desc = "无尽合服结算"
            ,do = fun([], _Role) ->
                endless_mgr:gm(merge_reward),
                ok
                  end
        }
        ,#gm_cmd{
            cmd = "无尽轮转"
            ,args = [
               {int, "类型", 1}
            ]
            ,desc = "无尽合服结算"
            ,do = fun([Type], Role) ->
                endless:gm_type(Role, Type)
                  end
        }
        ,#gm_cmd{
            cmd = "活动下一天"
            ,args = [
            ]
            ,desc = "活动下一天"
            ,do = fun([], Role = #role{m_var = MVar} ) ->
                sys_env:save(open_datetime, sys_env:srv_open_time() - ?day_s(1)),
                sys_env ! init_time,
                erlang:send_after(2000, whereis(guild_war_mgr), zero_update),
                holiday_mgr:reload(),
                guild_rank:info(zero),
                NRole = Role#role{m_var = MVar#m_var{last_reset_time = 0, last_reset_day = {0, 0, 0}}},
                global_event_listener:loop_daily_zero_hour(sys_env:get(server_type), date:day_of_the_week()),
                var:reset(NRole, zero_flush)
            end
        }
        ,#gm_cmd{
        cmd = "重置召唤时间"
        ,args = [
        ]
        ,desc = "重置召唤数据"
        ,do = fun([], Role) ->
            case recruit:gm_reset_time(Role) of
                {ok, NewRole} -> {reply, "重置召唤成功", NewRole};
                {false, Msg} -> {reply, Msg}
            end
        end
        }
        ,#gm_cmd{
            cmd = "联盟副本双倍"
            ,args = [
            ]
            ,desc = "联盟副本双倍"
            ,do = fun([], _Role) ->
                guild_dun_mgr:info(double_time),
                ok
            end
        }
        ,#gm_cmd{
            cmd = "盟主弹劾时间"
            ,args = [
            ]
            ,desc = "盟主弹劾时间"
            ,do = fun([], #role{guild_bag = #guild_bag{pid = Pid}}) ->
                guild:apply(async, Pid, {guild_handle, gm_set_leader_time, []}),
                ok
            end
        }
        ,#gm_cmd{
            cmd = "圣器过期时间"
            ,args = [
                {int, "圣器Id", 1}
                ,{int, "过期秒数", 60}
            ]
            ,desc = "圣器过期时间"
            ,do = fun([Id, Sec], Role) ->
                    case hallows:gm_set_endtime(Role, Id, Sec) of
                        {ok, NewRole} ->
                            {reply, "成功设置圣器过期时间", NewRole};
                        {false, Msg} ->
                            {reply, Msg}
                    end
            end
        }
        ,#gm_cmd{
            cmd = "设圣器阶数"
            ,args = [
                {int, "圣器Id", 1}
                ,{int, "step", 1}
            ]
            ,desc = "设圣器阶数"
            ,do = fun([Id, Step], Role) ->
                case hallows:gm_set_step(Role, Id, Step) of
                    {ok, NewRole} ->
                        {reply, "成功设置圣器阶数", NewRole};
                    {false, Msg} ->
                        {reply, Msg}
                end
                  end
        }
        ,#gm_cmd{
            cmd = "神器精炼"
            ,args = [
                {int, "圣器Id", 1}
                ,{int, "step", 1}
            ]
            ,desc = "神器精炼"
            ,do = fun([Id, Step], Role) ->
                case hallows_refine:gm_refine(Role, Id, Step) of
                    {ok, NewRole} ->
                        {reply, "成功设置神器精炼", NewRole};
                    {false, Msg} ->
                        {reply, Msg}
                end
                  end
        }
        ,#gm_cmd{
            cmd = "圣器重置"
            ,args = [
            ]
            ,desc = "重置圣器信息"
            ,do = fun([], Role) ->
                    hallows:gm(Role, {reset})
                  end
        }
        ,#gm_cmd{
            cmd = "圣器任务完成"
            ,args = [
                {int, "任务ID", 0}
            ]
            ,desc = "完成所有圣器任务"
            ,do = fun([Id], Role) ->
                    hallows:gm(Role, {finish_quest, Id})
                  end
        }
        ,#gm_cmd{
            cmd = "设圣器技能等级"
            ,args = [
                {int, "圣器ID", 1}
                ,{int, "技能等级", 0}
            ]
            ,desc = "设圣器技能等级"
            ,do = fun([Id, Step], Role) ->
                case hallows:gm(Role, {skill_lev_up, Id, Step}) of
                    {ok, NewRole} ->
                        {reply, "成功技能等级", NewRole};
                    {false, Msg} ->
                        {reply, Msg}
                end
            end
        }
        ,#gm_cmd{
            cmd = "七日目标全开"
            ,args = [
            ]
            ,desc = "七日目标全开"
            ,do = fun([], Role) ->
                Role2 = day_goals:gm_open(Role),
                {ok, Role2}
                  end
        }
        ,#gm_cmd{
            cmd = "竞技场每日奖励"
            ,args = [
            ]
            ,desc = "竞技场每日奖励"
            ,do = fun([], _Role) ->
                arena_mgr:info(daily_reward),
                {reply, "执行成功"}
            end
        }
        ,#gm_cmd{
            cmd = "竞技场提前结算"
            ,args = [
            ]
            ,desc = "竞技场提前结算"
            ,do = fun([], _Role) ->
                arena_mgr:info(gm_set_time),
                {reply, "执行成功"}
            end
        }
        ,#gm_cmd{
            cmd = "重置七天跨服排行"
            ,args = [
            ]
            ,desc = "重置七天跨服排行"
            ,do = fun([], _Role) ->
                days_rank_mgr:gm_del(1),
                {reply, "重置七天跨服排行"}
            end
        }
        ,#gm_cmd{
            cmd = "设跨服排行天数"
            ,args = [
                {int, "天", 1}
            ]
            ,desc = "修改开服时间"
            ,do = fun([Day], _Role) ->
                days_rank_mgr:gm_reset(Day),
                ok
            end
        }
        ,#gm_cmd{
            cmd = "重置天梯时间"
            ,args = [
            ]
            ,desc = "重置天梯时间"
            ,do = fun([], Role) ->
                sky_ladder:gm(Role, {reset_time})
            end
        }
        ,#gm_cmd{
            cmd = "天梯命令"
            ,args = [
                {int, "请求类型", 1}
            ]
            ,desc = "天梯命令 0每日结算 1亮眼表现"
            ,do = fun([Id], Role) ->
                sky_ladder:gm(Role, {info, Id}),
                ok
            end
        }
        ,#gm_cmd{
            cmd = "重置天梯点赞"
            ,args = [
            ]
            ,desc = "重置天梯点赞"
            ,do = fun([], Role) ->
                sky_ladder:gm(Role, {reset_worship})
            end
        }
        ,#gm_cmd{
            cmd = "设防沉迷"
            ,args = [
                {int, "状态", 2},
                {int, "年龄", 18}
            ]
            ,desc = "设防沉迷状态: 0:未认证，1:未成年，2:成年"
            ,do = fun([Code, Age], Role) ->
                case lists:member(Code, [?role_auth_id_card_adult, ?role_auth_id_card_child, ?role_auth_id_card_not]) of
                    true ->
                        NRole = role_auth:set_adult(Role, Code),
                        {ok, NewRole} = role_auth:set_timer(NRole, login),
                        {reply, "设置成功", NewRole};
                    _ -> {reply, "设置状态有误"}
                end
                  end
        }
        ,#gm_cmd{
            cmd = "防沉迷窗口"
            ,args = [
                {int, "类型", 1}
            ]
            ,desc = "防沉迷窗口"
            ,do = fun([Code], Role) ->
                role_auth:gm_apply(Role, Code)
                  end
        }
        ,#gm_cmd{
            cmd = "下个在线福利"
            ,args = [
            ]
            ,desc = "下个在线福利"
            ,do = fun([], Role) ->
                misc:gm(Role, {next_reward})
            end
        }
        ,#gm_cmd{
            cmd = "远征下一关"
            ,args = []
            ,do = fun([], Role) ->
                expedition:gm(Role, {next_guard})
            end
        }
        ,#gm_cmd{
            cmd = "机器人生成"
            ,args = [
                {int, "机器人ID", 10000}
                ,{int, "属性修正下限", 1000}
                ,{int, "属性修正上限", 1000}
            ]
            ,do = fun([Id, MinRatio, MaxRatio], Role = #role{arena_max_power = MaxPower1, max_power = MaxPower2, partner_bag = #partner_bag{partner_list = PartnerList}}) ->
                PowerRatio = util:rand(MinRatio, MaxRatio),
                MaxPower = max(MaxPower1, MaxPower2),
                Power = round(MaxPower * PowerRatio / 1000),
                MaxNum = min(5, length(PartnerList)),
                AvgPower = Power div MaxNum,
                #{partners := Partners} = robot:get(Role, Id, #{max_num => MaxNum, power => AvgPower}),
                Fun = fun(#partner{bid = Bid, all_attr = #attr{atk = Atk, hp_max = HpMax, def = Def, speed = Speed}, power = ParPower, star = Star, lev = Lev}, Acc) ->
                    Msg = util:fbin(?T("【英雄:~ts 攻:~w 血:~w 防:~w 速:~w 战力:~w 星级:~w 等级:~w】\n"), [(partner_data:get_base(Bid))#partner_base_data.name, Atk, HpMax, Def, Speed, ParPower, Star, Lev]),
                    case Acc of
                        <<>> -> Msg;
                        _ -> <<Acc/binary, Msg/binary>>
                    end
                end,
                PtnMsg = lists:foldl(Fun, <<>>, Partners),
                {reply, util:fbin(?T("~ts"), [PtnMsg])}
            end
        }
        ,#gm_cmd{
            cmd = "上传问卷答案"
            ,args = [
            ]
            ,do = fun([], Role) ->
                questionnaire:sumbit(Role, [{111,4,<<51,51,51>>},{110,4,<<51,51,51>>},{109,1,<<68>>},{108,1,<<68>>},{107,1,<<66>>},{106,3,<<67>>},{105,1,<<68>>},{104,1,<<68>>},{103,1,<<67>>},{102,1,<<67>>},{101,3,<<68>>},{100,3,<<68>>},{99,1,<<68>>},{98,1,<<68>>},{97,1,<<68>>}])
                  end
        }
        ,#gm_cmd{
            cmd = "天梯赛开启状态"
            ,args = [
                {int, "状态", 1}
            ]
            ,do = fun([Status], Role) ->
                sky_ladder:gm(Role, {open, Status})
            end
        }
        ,#gm_cmd{
            cmd = "清空录像"
            ,args = [
            ]
            ,desc = "清空录像"
            ,do = fun([], _Role) ->
                 replay_hall_mgr:info(gm_clear),
                 ok
            end
        }
        ,#gm_cmd{
            cmd = "删除公会日志"
            ,args = [
                {int, "状态", 1},
                {int, "状态", 1}
            ]
            ,desc = "删除公会日志"
            ,do = fun([StartNum, Num], Role) ->
                guild_handle:del_guild_log(Role, StartNum, Num),
                ok
                  end
        }
        ,#gm_cmd{
            cmd = "打机器人"
            ,args = [
                {int, "机器人ID", 10000}
            ]
            ,desc = "打机器人"
            ,do = fun([RobotId], Role) ->
                robot:start_combat(Role, RobotId),
                ok
            end
        }
        ,#gm_cmd{
            cmd = "远航刷新测试"
            ,args = [
                {int, "测试数量", 10000}
            ]
            ,do = fun([Num], Role) ->
                {BidLT, QualityLT} = shipping:gm_test_refresh(Role, Num, {[], []}),
                BidL = lists:keysort(2, BidLT),
                QualityL = lists:keysort(2, QualityLT),
                BidSum = lists:sum([Num1 || {_, Num1} <- BidL]),
                QualitySum = lists:sum([Num2 || {_, Num2} <- QualityL]),
                Fun = fun({Bid, Num3}, {AccMsg, Acc}) ->
                    Msg = util:fbin(?T("Bid：~w  数量:~w  比率:~w% \n"), [Bid, Num3, util:round(Num3/Acc * 1000)/10]),
                    {<<AccMsg/binary, Msg/binary>>, Acc}
                end,
                {PtnMsg1, _} = lists:foldl(Fun, {<<>>, BidSum}, BidL),
                {PtnMsg2, _} = lists:foldl(Fun, {<<>>, QualitySum}, QualityL),
                PtnMsg = <<"订单ID比率:\n"/utf8, PtnMsg1/binary, "品质比率:\n"/utf8, PtnMsg2/binary>>,
                {reply, util:fbin(?T("~ts"), [PtnMsg])}
            end
        }
        ,#gm_cmd{
            cmd = "特权礼包时间"
            ,args = [
                {int, "礼包ID", 101},
                {int, "过期时间", 86400},
                {int, "特权类型", 1}
            ]
            ,desc = "特权礼包时间"
            ,do = fun([Id, Time, Type], Role) ->
                NRole = privilege:gm_set_time(Role, Id, Time, Type),
                {reply, "修改成功", NRole}
            end
        }
        ,#gm_cmd{
            cmd = "活动召唤测试"
            ,args = [
                {int, "测试数量", 100},
                {int, "测试类型", 10},
                {int, "活动ID", 14012}
            ]
            ,do = fun([Num, Times, CampId], Role) ->
                case  recruit_holiday:gm_test_refresh(Role, CampId, Times, Num, []) of
                    {false, Msg} ->
                        {reply, Msg};
                    {NRole, BidLT} ->
                        BidL = lists:keysort(1, BidLT),
                        BidSum = lists:sum([Num1 || {_, Num1} <- BidL]),
                        Fun = fun({Bid, Num3}, {AccMsg, Acc}) ->
                            Msg = util:fbin(?T("id：~w  数量:~w  比率:~w% \n"), [Bid, Num3, util:round(Num3/Acc * 1000)/10]),
                            {<<AccMsg/binary, Msg/binary>>, Acc}
                        end,
                        {PtnMsg1, _} = lists:foldl(Fun, {<<>>, BidSum}, BidL),
                        PtnMsg = <<"物品ID比率:\n"/utf8, PtnMsg1/binary>>,
                        {reply, util:fbin(?T("~ts"), [PtnMsg]), NRole}
                end
            end
        }
        ,#gm_cmd{
        cmd = "精灵抽奖测试"
        ,args = [
            {int, "测试数量", 100},
            {int, "测试类型", 10}
        ]
        ,do = fun([Num, Times], Role) ->
            case  sprite_lottery:gm_test_refresh(Role, Times, Num, []) of
                {false, Msg} ->
                    {reply, Msg};
                {NRole, BidLT} ->
                    BidL = lists:keysort(1, BidLT),
                    BidSum = lists:sum([Num1 || {_, Num1} <- BidL]),
                    Fun = fun({Bid, Num3}, {AccMsg, Acc}) ->
                        Msg = util:fbin(?T("id：~w  数量:~w  比率:~w% \n"), [Bid, Num3, util:round(Num3/Acc * 1000)/10]),
                        {<<AccMsg/binary, Msg/binary>>, Acc}
                          end,
                    {PtnMsg1, _} = lists:foldl(Fun, {<<>>, BidSum}, BidL),
                    PtnMsg = <<"物品ID比率:\n"/utf8, PtnMsg1/binary>>,
                    {reply, util:fbin(?T("~ts"), [PtnMsg]), NRole}
            end
              end
    }
        ,#gm_cmd{
            cmd = "活动精英召唤测试"
            ,args = [
                {int, "测试数量", 100},
                {int, "测试类型", 10},
                {int, "活动ID", 14012}
            ]
            ,do = fun([Num, Times, CampId], Role) ->
                case  recruit_holiday_elite:gm_test_refresh(Role, CampId, Times, Num, []) of
                    {false, Msg} ->
                        {reply, Msg};
                    {NRole, BidLT} ->
                        BidL = lists:keysort(1, BidLT),
                        BidSum = lists:sum([Num1 || {_, Num1} <- BidL]),
                        Fun = fun({Bid, Num3}, {AccMsg, Acc}) ->
                            Msg = util:fbin(?T("id：~w  数量:~w  比率:~w% \n"), [Bid, Num3, util:round(Num3/Acc * 1000)/10]),
                            {<<AccMsg/binary, Msg/binary>>, Acc}
                              end,
                        {PtnMsg1, _} = lists:foldl(Fun, {<<>>, BidSum}, BidL),
                        PtnMsg = <<"物品ID比率:\n"/utf8, PtnMsg1/binary>>,
                        {reply, util:fbin(?T("~ts"), [PtnMsg]), NRole}
                end
                  end
        }
        ,#gm_cmd{
        cmd = "活动自选英雄召唤测试"
        ,args = [
            {int, "测试数量", 100},
            {int, "测试类型", 10},
            {int, "活动ID", 14012}
        ]
        ,do = fun([Num, Times, CampId], Role) ->
            case  recruit_holiday_lucky:gm_test_refresh(Role, CampId, Times, Num, []) of
                {false, Msg} ->
                    {reply, Msg};
                {NRole, BidLT} ->
                    BidL = lists:keysort(1, BidLT),
                    BidSum = lists:sum([Num1 || {_, Num1} <- BidL]),
                    Fun = fun({Bid, Num3}, {AccMsg, Acc}) ->
                        Msg = util:fbin(?T("id：~w  数量:~w  比率:~w% \n"), [Bid, Num3, util:round(Num3/Acc * 1000)/10]),
                        {<<AccMsg/binary, Msg/binary>>, Acc}
                          end,
                    {PtnMsg1, _} = lists:foldl(Fun, {<<>>, BidSum}, BidL),
                    PtnMsg = <<"物品ID比率:\n"/utf8, PtnMsg1/binary>>,
                    {reply, util:fbin(?T("~ts"), [PtnMsg]), NRole}
            end
              end
    }
        ,#gm_cmd{
            cmd = "精英赛下阶段"
            ,args = [
            ]
            ,desc = "精英赛下阶段"
            ,do = fun([], Role) ->
                    case cluster_lib:center_node() == big_world_lib:center_node() of
                        true ->
                            big_world_lib:cast(center, gen_fsm, send_event, [c_arena_elite_mgr, timeout]);
                        _ ->
                            big_world_lib:cast(center, gen_fsm, send_event, [c_arena_elite_mgr, timeout]),
                            cluster_lib:cast(center, gen_fsm, send_event, [c_arena_elite_mgr, timeout])
                    end,
                    notice:broadcast(sys_top, util:fbin("~ts设置了精英赛下阶段", [color:format({role, Role#role.name})])),
                    ok
            end
        }
        ,#gm_cmd{
            cmd = "获取周报数据"
            ,args = [
            ]
            ,do = fun([], Role = #role{id = RoleId}) ->
                case  role_weekly_lib:gm_get_weekly_data(RoleId) of
                    {false, Msg} ->
                        {reply, Msg};
                    Record = {StartTime, EndTime, FaceId, Name, Lev, Power, TagList, MaxStarPartners, MostUsedPartners, GetPartnersNum, RankList, GetGold, GetHigh, GetCrystal, LoginDay, AveTime, ExpireTime, Flag} ->
                        {reply, util:fbin(?T("本周期开始时间：~w，结束时间：~w，角色头像Id：~w，角色名：~w, 角色等级：~w，战力：~w，标签库：~w，最大星级的5个伙伴：~w，最常使用的英雄：~w，获取五星英雄数；~w，玩法排名：~w，获取钻石：~w，获取高级召唤券：~w，获取水晶：~w，登录天数：~w，平均时长：~w，过期时间：~w，是否官方包：~w，"),
                            [StartTime, EndTime, FaceId, util:cn(Name), Lev, Power, TagList, MaxStarPartners, MostUsedPartners, GetPartnersNum, RankList, GetGold, GetHigh, GetCrystal, LoginDay, AveTime, ExpireTime, Flag]), Role}
                end
                  end
        }
        ,#gm_cmd{
            cmd = "精英赛开战"
            ,args = [
            ]
            ,desc = "精英赛开战"
            ,do = fun([], Role) ->
                arena_elite_mgr:m(),
                notice:broadcast(sys_top, util:fbin("~ts设置了精英赛开战/休息", [color:format({role, Role#role.name})])),
                ok
                  end
        }
        ,#gm_cmd{
            cmd = "精英赛重置"
            ,args = [
            ]
            ,desc = "精英赛重置"
            ,do = fun([], Role) ->
                big_world_lib:cast(center, c_arena_elite_mgr, clean, []),
                notice:broadcast(sys_top, util:fbin("~ts清空重置了精英赛", [color:format({role, Role#role.name})])),
                ok
            end
        }
        ,#gm_cmd{
            cmd = "精英赛加载机器人"
            ,args = [
            ]
            ,desc = "精英赛加载机器人"
            ,do = fun([], Role) ->
                big_world_lib:cast(center, c_arena_elite_mgr, add_robot, []),
                notice:broadcast(sys_top, util:fbin("~ts操作精英赛加载机器人", [color:format({role, Role#role.name})])),
                ok
            end
        }
        ,#gm_cmd{
            cmd = "精英赛计算战力"
            ,args = [
            ]
            ,desc = "精英赛计算战力"
            ,do = fun([], Role) ->
                big_world_lib:cast(center, c_arena_elite_mgr, update_match_power, []),
                notice:broadcast(sys_top, util:fbin("~ts操作精英赛计算战力", [color:format({role, Role#role.name})])),
                ok
            end
        }
        ,#gm_cmd{
            cmd = "设精英赛等级"
            ,args = [
                {int, "精英赛段位等级", 20}
            ]
            ,desc = "设精英赛等级"
            ,do = fun([Lev], Role) ->
                    Role2 = arena_elite_lib:gm_set_lev(Role, Lev),
                    {ok, Role2}
            end
        }
        ,#gm_cmd{
            cmd = "设精英赛积分"
            ,args = [
                {int, "精英赛段位积分", 1}
            ]
            ,desc = "设精英赛积分"
            ,do = fun([Score], Role) ->
                Role2 = arena_elite_lib:gm_set_score(Role, Score),
                {ok, Role2}
                  end
        }
        ,#gm_cmd{
            cmd = "精英赛同步排行"
            ,args = [
            ]
            ,desc = "精英赛同步排行"
            ,do = fun([], _Role) ->
                arena_elite_mgr:info(sync_rank_data),
                ok
                  end
        }
        ,#gm_cmd{
            cmd = "邀请人数"
            ,args = [
                {int, "ID", 1},
                {int, "数量", 1}
            ]
            ,desc = "设置邀请数量"
            ,do = fun([Id, Num], Role) ->
                    invite_code:gm(Role, {set_num, Id, Num})
            end
        }
        ,#gm_cmd{
            cmd = "幻化解锁"
            ,args = [
                {int, "ID", 1}
            ]
            ,desc = "神器幻化解锁"
            ,do = fun([Id], Role) ->
                hallows_look:gm(Role, {open, Id})
            end
        }
        ,#gm_cmd{
            cmd = "设世界等级"
            ,args = [
                {int, "等级"}
            ]
            ,desc = "设置世界等级"
            ,do = fun([NewWorldLev], _Role) ->
                  sys_env:set(world_lev, NewWorldLev),
                  cluster_dynamic_group:sync_world_lev(),
                  role_group:pack_send(world, 10905, {world_lev:get_world_lev()}),
                  {reply, util:fbin(?T("world_lev=~w"), [world_lev:get_world_lev()])}
            end
        }
        ,#gm_cmd{
            cmd = "设神装引导世界等级"
            ,args = [
            ]
            ,desc = "设神装引导世界等级"
            ,do = fun([], _Role) ->
                  world_lev:info(gm_set_lev),
                  ok
            end
        }
        ,#gm_cmd{
            cmd = "元素圣殿重置"
            ,args = [
            ]
            ,do = fun([], Role = #role{m_element_temple = MElementTemple}) ->
                element_temple_mgr:info(reset),
                NRole = Role#role{m_element_temple = MElementTemple#m_element_temple{combat_list = []}},
                element_temple:push_base(NRole),
                {reply, ?T("重置成功而"), NRole}
            end
        }
        ,#gm_cmd{
            cmd = "清空动态跨服"
            ,args = [
            ]
            ,desc = "清空动态跨服"
            ,do = fun([], _Role) ->
                  cluster_lib:cast(center, c_cluster_dynamic_group, info, [gm_clear]),
                  {reply, ?T("清空成功")}
            end
        }
        ,#gm_cmd{
            cmd = "重置动态跨服"
            ,args = [
            ]
            ,desc = "重置动态跨服"
            ,do = fun([], _Role) ->
                  cluster_lib:cast(center, c_cluster_dynamic_group, info, [reset]),
                  {reply, ?T("清空成功")}
            end
        }
        ,#gm_cmd{
            cmd = "星河神殿进化"
            ,args = [
                {int, "位置", 1}
                ,{int, "挑战次数", 1}
            ]
            ,desc = "星河神殿进化"
            ,do = fun([Pos, Num], _Role) ->
                primus_mgr:info({gm_uplev, Pos, Num}),
                ok
            end
        }
        ,#gm_cmd{
            cmd = "圣物等级"
            ,args = [
                {int, "ID", 1}
                ,{int, "等级", 1}
            ]
            ,desc = "设置圣物等级"
            ,do = fun([Id, Lev], Role) ->
                    halidom:gm(Role, {set_lev, Id, Lev})
            end
        }
        ,#gm_cmd{
            cmd = "圣物进阶"
            ,args = [
                {int, "ID", 1}
                ,{int, "阶数", 1}
            ]
            ,desc = "设置圣物阶数"
            ,do = fun([Id, Step], Role) ->
                    halidom:gm(Role, {set_step, Id, Step})
            end
        }
        ,#gm_cmd{
            cmd = "砸蛋测试"
            ,args = [
                {int, "测试数量", 100}
            ]
            ,do = fun([Num], Role) ->
                case  holiday_break_egg:gm_test_refresh(Role, Num, []) of
                    {false, Msg} ->
                        {reply, Msg};
                    {NRole, BidLT} ->
                        BidL = lists:keysort(2, BidLT),
                        BidSum = lists:sum([Num1 || {_, Num1} <- BidL]),
                        Fun = fun({Bid, Num3}, {AccMsg, Acc}) ->
                            Msg = util:fbin(?T("id：~w  数量:~w  比率:~w% \n"), [Bid, Num3, util:round(Num3/Acc * 1000)/10]),
                            {<<AccMsg/binary, Msg/binary>>, Acc}
                        end,
                        {PtnMsg1, _} = lists:foldl(Fun, {<<>>, BidSum}, BidL),
                        PtnMsg = <<"物品ID比率:\n"/utf8, PtnMsg1/binary>>,
                        {reply, util:fbin(?T("~ts"), [PtnMsg]), NRole}
                end
                  end
        }
        ,#gm_cmd{
            cmd = "清空砸蛋限制"
            ,args = []
            ,do = fun([], Role) ->
                case  holiday_lib:get_open_holiday(Role, ?hd_93024_func_break_egg) of
                    #holiday{camp_id = CampId} ->
                        sys_env:del({holiday_break_egg_mgr, CampId}),
                        EggTypeL = holiday_break_egg:init_egg_type(),
                        NRole = Role#role{m_break_egg = #m_break_egg{camp_id = CampId, egg_type = EggTypeL}},
                        {reply, ?T("清空成功"), NRole};
                    _ ->
                        {reply, ?T("活动未开启")}
                end
            end
        }
        ,#gm_cmd{
            cmd = "匹配仓检ID"
            ,args = [
            ]
            ,desc = "匹配仓检ID"
            ,do = fun([], Role) ->
                    List = personal_push_gift:gm_warehouse_check(Role),
                    Fun = fun(Id, AccMsg) ->
                        Msg = util:fbin(?T("id：~w \n"), [Id]),
                        <<AccMsg/binary, Msg/binary>>
                    end,
                    RtnMsg = lists:foldl(Fun, <<>>, List),
                {reply, util:fbin(?T("匹配仓检id:\n~ts"), [RtnMsg])}
                  end
        }
        ,#gm_cmd{
            cmd = "重置RFM礼包"
            ,args = [
            ]
            ,desc = "重置RFM礼包"
            ,do = fun([], Role) ->
                {ok, NRole} = personal_push_gift:gm_reset(Role),
                {reply, ?T("重置成功"), NRole}
                  end
        }
        ,#gm_cmd{
            cmd = "设置RFM"
            ,args = [
                {int, "最近一次充值距今秒数", 1}
                ,{int, "15天内次数", 1}
                ,{int, "15天内金额", 1}
            ]
            ,desc = "设置RFM"
            ,do = fun([Time, Count, Money], Role) ->
                {ok, NRole} = personal_push_gift:gm_set_rfm(Role, Time, Count, Money),
                {reply, ?T("设置成功"), NRole}
                  end
        }
        ,#gm_cmd{
            cmd = "查看当前RFM"
            ,args = [
            ]
            ,desc = "查看当前RFM"
            ,do = fun([], Role) ->
                [RecncyScore, FrequencyScore, MonetaryScore] = personal_push_gift:gm_get_rfm(Role),
                {reply, util:fbin(?T("R:~w, F:~w, M:~w"), [RecncyScore, FrequencyScore, MonetaryScore])}
                  end
        }
        ,#gm_cmd{
            cmd = "激活RFM礼包"
            ,args = [
                {int, "礼包id", 1}
            ]
            ,desc = "激活RFM礼包"
            ,do = fun([Id], Role) ->
                        case personal_push_gift:gm_fire_gift(Role, Id) of
                            {ok, NRole} ->
                                {reply, ?T("激活成功"), NRole};
                            {false, Msg} ->
                                {reply, Msg};
                            _ ->
                                {reply, ?T("激活失败")}
                        end
                  end
        }
        ,#gm_cmd{
            cmd = "神装副本3星通关"
            ,args = [
                {int, "通关星数", 3}
                ,{int, "章节id", 1}
                ,{int, "关卡id", 1}
            ]
            ,do = fun([Star, ChapterId, DunId], Role) ->
                {ok, NRole} = dungeon_heaven_lib:gm_open_full_star(Role, Star, ChapterId, DunId),
                {reply, ?T("设置成功"), NRole}
            end
        }
        ,#gm_cmd{
            cmd = "杂货店限购重置"
            ,args = [
            ]
            ,do = fun([], Role) ->
                holiday_groupon:exchange_clean_buy(all),
                {reply, ?T("设置成功")}
            end
        }
        ,#gm_cmd{
            cmd = "神装抽奖测试"
            ,args = [
                {int, "测试数量", 100},
                {int, "测试类型", 10},
                {int, "石像ID", 1},
                {int, "物品ID", 0}
            ]
            ,do = fun([Num, Times, GroupId, ItemBid], Role) ->
                case  holy_eqm_lottery:gm_test_refresh(Role, GroupId, Times, Num, {[], []}) of
                    {false, Msg} ->
                        {reply, Msg};
                    {NRole, {BidLT, ClassLT}} ->
                        BidL = lists:keysort(2, BidLT),
                        BidSum = lists:sum([Num1 || {_, Num1} <- BidL]),
                        ClassSum = lists:sum([Num2 || {_, Num2} <- ClassLT]),
                        Fun = fun({Bid, Num3}, {AccMsg, Acc}) ->
                            Msg = util:fbin(?T("id：~w  数量:~w  比率:~w% \n"), [Bid, Num3, util:round(Num3/Acc * 1000)/10]),
                            {<<AccMsg/binary, Msg/binary>>, Acc}
                              end,
%%                        {PtnMsg1, _} = lists:foldl(Fun, {<<>>, BidSum}, BidL),
                        BidNum = case lists:keyfind(ItemBid, 1, BidLT) of
                                     {_, BidNumT} -> BidNumT;
                                     _ -> 0
                                 end,
                        PtnMsg1 = <<>>,
                        {PtnMsg2, _} = lists:foldl(Fun, {<<>>, ClassSum}, ClassLT),
                        PtnMsg = <<"物品ID比率:\n"/utf8, PtnMsg1/binary, "库比率:\n"/utf8, PtnMsg2/binary>>,
                        {reply, util:fbin(?T("~ts,\n 物品:~w 出现了~w"), [PtnMsg, ItemBid, BidNum]), NRole}
                end
                  end
        }
        ,#gm_cmd{
            cmd = "召唤测试"
            ,args = [
                {int, "测试数量", 100},
                {int, "测试类型", 10},
                {int, "组ID", 100}
            ]
            ,do = fun([Num, Times, GroupId], Role) ->
                case  recruit:gm_test_refresh(Role, GroupId, Times, Num, {[], []}) of
                    {false, Msg} ->
                        {reply, Msg};
                    {NRole, {BidLT, ClassLT}} ->
                        BidL = lists:keysort(2, BidLT),
                        BidSum = lists:sum([Num1 || {_, Num1} <- BidL]),
                        ClassSum = lists:sum([Num2 || {_, Num2} <- ClassLT]),
                        Fun = fun({Bid, Num3}, {AccMsg, Acc}) ->
                            Msg = util:fbin(?T("id：~w  数量:~w  比率:~w% \n"), [Bid, Num3, util:round(Num3/Acc * 1000)/10]),
                            {<<AccMsg/binary, Msg/binary>>, Acc}
                              end,
                        {PtnMsg1, _} = lists:foldl(Fun, {<<>>, BidSum}, BidL),
                        {PtnMsg2, _} = lists:foldl(Fun, {<<>>, ClassSum}, ClassLT),
                        PtnMsg = <<"物品ID比率:\n"/utf8, PtnMsg1/binary, "库比率:\n"/utf8, PtnMsg2/binary>>,
                        {reply, util:fbin(?T("~ts"), [PtnMsg]), NRole}
                end
                  end
        }
        ,#gm_cmd{
            cmd = "先知测试"
            ,args = [
                {int, "测试数量", 100},
                {int, "组ID", 100}
            ]
            ,do = fun([Num, GroupId], Role) ->
                case  recruit_high:gm_test_refresh(Role, GroupId, 1, Num, {[], []}) of
                    {false, Msg} ->
                        {reply, Msg};
                    {NRole, {BidLT, ClassLT}} ->
                        BidL = lists:keysort(2, BidLT),
                        BidSum = lists:sum([Num1 || {_, Num1} <- BidL]),
                        ClassSum = lists:sum([Num2 || {_, Num2} <- ClassLT]),
                        Fun = fun({Bid, Num3}, {AccMsg, Acc}) ->
                            Msg = util:fbin(?T("id：~w  数量:~w  比率:~w% \n"), [Bid, Num3, util:round(Num3/Acc * 1000)/10]),
                            {<<AccMsg/binary, Msg/binary>>, Acc}
                              end,
                        {PtnMsg1, _} = lists:foldl(Fun, {<<>>, BidSum}, BidL),
                        {PtnMsg2, _} = lists:foldl(Fun, {<<>>, ClassSum}, ClassLT),
                        PtnMsg = <<"物品ID比率:\n"/utf8, PtnMsg1/binary, "库比率:\n"/utf8, PtnMsg2/binary>>,
                        {reply, util:fbin(?T("~ts"), [PtnMsg]), NRole}
                end
                  end
        }
        ,#gm_cmd{
            cmd = "置换测试"
            ,args = [
                {int, "伙伴ID", 10401},
                {int, "次数", 100}
            ]
            ,do = fun([PBid, Num], Role) ->
                case  recruit_convert:gm_test_refresh(Role, PBid, Num, {[], []}) of
                    {false, Msg} ->
                        {reply, Msg};
                    {NRole, {BidLT, ClassLT}} ->
                        BidL = lists:keysort(2, BidLT),
                        BidSum = lists:sum([Num1 || {_, Num1} <- BidL]),
                        ClassSum = lists:sum([Num2 || {_, Num2} <- ClassLT]),
                        Fun = fun({Bid, Num3}, {AccMsg, Acc}) ->
                            Msg = util:fbin(?T("id：~w  数量:~w  比率:~w% \n"), [Bid, Num3, util:round(Num3/Acc * 1000)/10]),
                            {<<AccMsg/binary, Msg/binary>>, Acc}
                              end,
                        {PtnMsg1, _} = lists:foldl(Fun, {<<>>, BidSum}, BidL),
                        PtnMsg = <<"伙伴ID比率:\n"/utf8, PtnMsg1/binary>>,
                        {reply, util:fbin(?T("~ts"), [PtnMsg]), NRole}
                end
                  end
        }
        ,#gm_cmd{
            cmd = "活动boss重置"
            ,args = [
            ]
            ,do = fun([], Role) ->
                    NRole = holiday_boss:gm_ref(Role),
                    {reply, ?T("活动boss重置成功"), NRole}
            end
        }
        ,#gm_cmd{
            cmd = "战令重载"
            ,args = [
            ]
            ,do = fun([], Role) ->
                {ok, NRole} = holiday_war_order:gm_reload(Role),
                {reply, ?T("战令重置成功"), NRole}
            end
        }
        ,#gm_cmd{
            cmd = "新春福袋轮次"
            ,args = [
                {int, "次数", 1}
            ]
            ,do = fun([Round], Role = #role{m_holiday_optional_lottery = MH = #m_holiday_optional_lottery{}}) ->
                MaxRound = holiday_optional_lottery_data:get_const(max_round),
                NRole = Role#role{m_holiday_optional_lottery = MH#m_holiday_optional_lottery{round = min(MaxRound, Round)}},
                holiday_optional_lottery:push_base_info(NRole),
                {ok, NRole}
                  end
        }
        ,#gm_cmd{
            cmd = "周卡前一天"
            ,args = [
            ]
            ,desc = "周卡前一天"
            ,do = fun([], Role) ->
                week_card:gm_before(Role)
            end
        }
        ,#gm_cmd{
            cmd = "皮肤过期"
            ,args = [
                {int, "皮肤ID", 101}
            ]
            ,desc = "皮肤过期"
            ,do = fun([SkinId], Role) ->
                NRole = partner_skin:gm_time_out(Role, SkinId),
               {reply, ?T("皮肤过期成功"), NRole}
            end
        }
        ,#gm_cmd{
            cmd = "登陆0点更新"
            ,args = []
            ,desc = "进入一次0点更新"
            ,do = fun([], Role = #role{m_var = MVar}) ->
                NRole = Role#role{m_var = MVar#m_var{last_reset_time = 0, last_reset_day = {0, 0, 0}}},
                util:set_timer('delay_kick_out', 1, {stop, normal, ?T("模拟登陆0点更新")}),
                {ok, NRole}
            end
        }
        ,#gm_cmd{
            cmd = "跨服竞技开启"
            ,args = [
                {int, "状态", 1}
            ]
            ,do = fun([Status], Role) ->
                arena_cluster_mgr:gm(Role, {open, Status})
             end
        }
        ,#gm_cmd{
            cmd = "勇者夺宝下阶段"
            ,args = []
            ,desc = "勇者夺宝下阶段"
            ,do = fun([], _Role) ->
                big_world_lib:cast(center, c_holiday_snatch_mgr, m, []),
                {reply, ?T("设置成功")}
            end
        }
        ,#gm_cmd{
            cmd = "粉丝排行结算"
            ,args = []
            ,desc = "粉丝排行结算"
            ,do = fun([], _Role) ->
                role_room_mgr:info(room_fans_rank_award),
                {reply, ?T("粉丝排行结算成功")}
            end
        }
        ,#gm_cmd{
            cmd = "设试炼之境难度"
            ,args = [
                {int, "轮次", 1},
                {int, "难度", 1},
                {int, "关卡", 1}

            ]
            ,desc = "设试炼之境难度"
            ,do = fun([Round, Difficulty, OrderId], Role) ->
                holiday_boss_new:gm_set_round(Role, Round, Difficulty, OrderId)
            end
        }
        ,#gm_cmd{
            cmd = "成长记录"
            ,args = [
                {int, "任务ID", 1}
            ]
            ,desc = "成长记录"
            ,do = fun([Id], Role) ->
                room_grow:gm_set_log(Role, Id)
            end
            }
        ,#gm_cmd{
            cmd = "初始成长之路"
            ,args = [
            ]
            ,desc = "初始成长之路"
            ,do = fun([], Role) ->
                room_grow:gm_init(Role)
            end
        }
        ,#gm_cmd{
            cmd = "回归人数"
            ,args = [
                {int, "ID", 1},
                {int, "数量", 1}
            ]
            ,desc = "设置邀请数量"
            ,do = fun([Id, Num], Role) ->
                invite_code_return:gm(Role, {set_num, Id, Num})
                  end
        }
        ,#gm_cmd{
            cmd = "宠物出行"
            ,args = [
            ]
            ,desc = "宠物出行"
            ,do = fun([], Role) ->
                    case home_pet_lib:gm_do_out(Role) of
                        {false, Msg} ->
                            {reply, Msg};
                        {ok, Role2} ->
                            {reply, "宠物出行成功", Role2}
                    end
            end
        }
        ,#gm_cmd{
            cmd = "宠物回家"
            ,args = [
            ]
            ,desc = "宠物回家"
            ,do = fun([], Role) ->
                    case home_pet_lib:gm_go_home(Role) of
                        {false, Msg} ->
                            {reply, Msg};
                        {ok, Role2} ->
                            {reply, "宠物回家成功", Role2}
                    end
            end
        }
        ,#gm_cmd{
            cmd = "宠物解锁"
            ,args = [
            ]
            ,desc = "宠物解锁"
            ,do = fun([], Role) ->
                {ok, NRole} = home_pet_lib:gm_fire_open(Role),
                {reply, "宠物解锁成功", NRole}
            end
        }
        ,#gm_cmd{
            cmd = "宠物恢复精力"
            ,args = [
                {int, "值", 100}
            ]
            ,desc = "宠物恢复精力"
            ,do = fun([Val], Role) ->
                NRole = home_pet_lib:gm_set_vigor(Role, Val),
                {reply, "宠物恢复精力成功 ", NRole}
            end
        }
        ,#gm_cmd{
            cmd = "家园重置"
            ,args = [
            ]
            ,desc = "家园重置"
            ,do = fun([], Role) ->
                {ok, NRole} = home_lib:gm_reset(Role),
                {reply, "家园重置", NRole}
            end
        }
        ,#gm_cmd{
            cmd = "联盟副本通关章节"
            ,args = [
                {int, "章节ID", 1}
            ]
            ,desc = ""
            ,do = fun([Id], Role) ->
                {ok, guild_dun_lib:gm_pass(Role, 1, Id)}
            end
        }
        ,#gm_cmd{
            cmd = "设家园挂机时间"
            ,args = [
                {int, "小时", 1}
            ]
            ,desc = ""
            ,do = fun([Hour], Role) ->
                {ok, NRole} = home:gm_set_hook_time(Role, Hour),
                home:push_change_data(NRole),
                {ok, NRole}
            end
        }
        ,#gm_cmd{
            cmd = "宠物出行测试"
            ,args = [
                {int, "食物id", 100},
                {int, "道具id", 0},
                {int, "次数", 1}
            ]
            ,do = fun([FoodId, ItemId, Count], Role) ->
                        PtnMsg = home_pet_evt:gm_home_pet_test(Role, FoodId, ItemId, Count, <<>>),
                        {reply, util:fbin(?T("~ts"), [PtnMsg])}
            end
        }
        ,#gm_cmd{
            cmd = "随机商店刷新测试"
            ,args = [
                {int, "测试数量", 10000}
                ,{type, "商店类型", 43}
            ]
            ,do = fun([Num, Type], Role) ->
                {BidLT, QualityLT} = exchange:gm_test_refresh(Role, Type, Num, {[], []}),
                BidL = lists:keysort(2, BidLT),
                QualityL = lists:keysort(2, QualityLT),
                BidSum = lists:sum([Num1 || {_, Num1} <- BidL]),
                QualitySum = lists:sum([Num2 || {_, Num2} <- QualityL]),
                Fun = fun({Bid, Num3}, {AccMsg, Acc}) ->
                    Msg = util:fbin(?T("id：~w  数量:~w  比率:~w% \n"), [Bid, Num3, util:round(Num3/Acc * 1000)/10]),
                    {<<AccMsg/binary, Msg/binary>>, Acc}
                      end,
                {PtnMsg1, _} = lists:foldl(Fun, {<<>>, BidSum}, BidL),
                {PtnMsg2, _} = lists:foldl(Fun, {<<>>, QualitySum}, QualityL),
                PtnMsg = <<"物品ID比率:\n"/utf8, PtnMsg1/binary, "库比率:\n"/utf8, PtnMsg2/binary>>,
                {reply, util:fbin(?T("~ts"), [PtnMsg])}
                  end
        }
        ,#gm_cmd{
            cmd = "清除冷却时间"
            ,args = [
                {int, "层数ID", 10}
            ]
            ,do = fun([Floor], Role) ->
                adventure:gm(Role, {clear_time, Floor}),
                {reply, ?T("清空成功")}
            end
        }
        ,#gm_cmd{
            cmd = "查看英雄ID"
            ,args = [
            ]
            ,do = fun([], #role{partner_bag = #partner_bag{partner_list = PL}}) ->
                Fun = fun(#partner{id = PId, bid = PBid, star = Star, lev = Lev}, AccMsg) ->
                    Msg = util:fbin(?T("id：~w bid:~w ~ts 星级:~w  等级:~w \n"), [PId, PBid, (partner_data:get_base(PBid))#partner_base_data.name, Star, Lev]),
                    <<AccMsg/binary, Msg/binary>>
                end,
                PtnMsg = lists:foldl(Fun, <<>>, PL),
                {reply, util:fbin(?T("~ts"), [PtnMsg])}
            end
        }
        ,#gm_cmd{
            cmd = "设晶碑等级"
            ,args = [
                {int, "等级", 1}
            ]
            ,do = fun([Lev], Role) ->
                case resonate_lib:gm_set_lev(Role, Lev) of
                    {ok, NewRole} -> {reply, "设置成功", NewRole};
                    {false, Msg} -> {reply, Msg}
                end
            end
        }
        ,#gm_cmd{
            cmd = "设赋能过期"
            ,args = [
                {int, "分钟", 1}
            ]
            ,do = fun([Min], Role) ->
                partner:gm_set_overdue_time(Role, Min)
            end
        }
        ,#gm_cmd{
            cmd = "快速炼金"
            ,args = [
            ]
            ,do = fun([], Role) ->
                resonate_extract:gm_extract_award(Role)
            end
        }
        ,#gm_cmd{
            cmd = "炼金完成"
            ,args = [
                {int, "完成次数", 30}
            ]
            ,do = fun([Num], Role) ->
                resonate_extract:gm_set_do_num(Role, Num)
                  end
        }
        ,#gm_cmd{
            cmd = "竞技场挑战"
            ,args = [
                {int, "次数", 30}
            ]
            ,do = fun([Num], Role = #role{m_arena = MArena}) ->
                 NewRole = Role#role{m_arena = MArena#m_arena{had_combat_num = Num}},
                {ok, NewRole}
                  end
        }
        ,#gm_cmd{
            cmd = "减少精灵孵化点"
            ,args = [
                {int, "孵化器id", 1}
                ,{int, "减少点数", 99999}
            ]
            ,do = fun([Id, DoPoint], Role) ->
                case sprite_hatch:gm_del_do_point(Role, Id, DoPoint) of
                    {ok, NewRole} -> {reply, "操作成功", NewRole};
                    {false, Msg} -> {reply, Msg}
                end
            end
        }
        ,#gm_cmd{
            cmd = "重置精灵保底数据"
            ,args = [
            ]
            ,do = fun([], Role) ->
                sprite_hatch:gm_ref_baodi(Role)
            end
        }
        ,#gm_cmd{
            cmd = "开启精灵蛋"
            ,args = [
                {int, "精灵蛋id", 10603},
                {int, "开启次数", 10}
            ]
            ,do = fun([ItemId, Count], Role) ->
                {PtnMsg, Msg2} = sprite_hatch:gm_open_egg(Role, ItemId, Count, 1, <<>>, []),
                {reply, util:fbin(?T("~ts  ~ts"), [PtnMsg, Msg2])}
            end
        }
        ,#gm_cmd{
            cmd = "屏蔽词重载"
            ,args = [
            ]
            ,do = fun([], _Role) ->
                keyword:reload(),
                ok
            end
        }
        ,#gm_cmd{
            cmd = "代金劵推送"
            ,args = [
                {int, "类型", 2}
            ]
            ,do = fun([Type], #role{id = {Rid, _}, platform = PlatForm, zone_id = ZoneId}) ->
                Json = case Type == 2 of
                    true ->
                        ejson:encode({[{type, Type}]});
                    _ ->
                        Roles = [[Rid, PlatForm, ZoneId]],
                        ejson:encode({[{roles, Roles},{type, Type}]})
                end,
                adm:notice_bond(Json),
                ok
            end
        }
        ,#gm_cmd{
            cmd = "秘境重置"
            ,args = []
            ,do = fun([], Role) ->
                guild_secret_area_mgr:gm_reset_boss(Role),
                ok
            end
         }
        ,#gm_cmd{
            cmd = "全服禁言"
            ,args = [
                {int, "类型", 1}
                ,{int, "是否禁言", 0}
                ,{string, "限制类型", "[]"}
            ]
            ,do = fun([Type, Bool, String], Role) ->
                {ok, List} = util:string_to_term(String),
                case Type == 1 of
                    true ->
                        Boolean = util:if_true(Bool == 1, true, false),
                        sys_env:save(sys_ban_rename, Boolean),
                        ok;
                    _ ->
                        BanList = util:if_true(Bool == 1, List, []),
                        sys_env:save(sys_ban_channel, BanList),
                        ok
                end
            end
        }
        ,#gm_cmd{
            cmd = "秘境重置次数"
            ,args = []
            ,do = fun([], Role) ->
                    {RoleGid, RoleNumber, _, _, Dps, LastUpdateTime} = var:get_var(Role, other, ?var_other_guild_secret_time, {{0, <<>>}, 0, 0, 0, 0, 0}),
                    NewRole = var:set_var(Role, other, ?var_other_guild_secret_time, {RoleGid, RoleNumber, 0, 0, Dps, LastUpdateTime}),
                    {ok, NewRole}
              end
        }
        ,#gm_cmd{
              cmd = "更换秘境难度"
              ,args = [
                    {int, "boss_id", 91001}
                ]
             ,do = fun([BossId], Role) ->
                        guild_secret_area_mgr:gm_change_boss_id(BossId, Role),
                        ok
                      end
              }
        ,#gm_cmd{
            cmd = "秘境结算"
            ,args = []
            ,do = fun([], Role) ->
                guild_secret_area_mgr:gm_count(Role),
                ok
                  end
        }
        ,#gm_cmd{
            cmd = "宝库放入"
            ,args = [
                {int, "boss_id", 91001}
                ,{int, "time", 1}
            ]
            ,do = fun([BossId, Time], Role) ->
               guild_secret_area_mgr:gm_put_into(BossId, Time, Role),
                ok
                  end
        }
        ,#gm_cmd{
            cmd = "宝库放入物品"
            ,args = [
                {int, "base_id", 10001}
                ,{int, "num", 1}
            ]
            ,do = fun([BaseId, Num], Role) ->
                guild_secret_area_mgr:gm_put_into_item(BaseId, Num, Role),
                ok
                  end
        }
        ,#gm_cmd{
            cmd = "投票清除"
            ,args = []
            ,do = fun([], _Role) ->
                voting_mgr:gm_delete(),
                ok
                end
        }
        ,#gm_cmd{
            cmd = "奇遇刷题"
            ,args = []
            ,do = fun([], Role) ->
                encounter:update_question(Role)
                  end
        }
        ,#gm_cmd{
            cmd = "奇遇初始化"
            ,args = []
            ,do = fun([], Role) ->
               {ok, Role#role{m_encounter = #m_encounter{}}}
                  end
        }
        ,#gm_cmd{
            cmd = "奇遇指定刷题"
            ,args = [
                {int, "id", 1}
            ]
            ,do = fun([Id], Role = #role{m_encounter = Encounter}) ->
                NewEncounter = Encounter#m_encounter{must_id = Id},
                NewRole = Role#role{m_encounter = NewEncounter},
                encounter:update_question(NewRole)
                  end
        }
        ,#gm_cmd{
            cmd = "大富翁刷地图"
            ,args = [
                {int, "id", 1}
            ]
            ,do = fun([Id], Role) ->
                NewRole = monopoly_maps:gm_update_stage(Id, Role),
                {ok, NewRole}
            end
         }

         ,#gm_cmd{
                cmd = "合服目标清空"
                ,args = []
                ,do = fun([], Role) ->
                        holiday_merge_goal_mgr:gm_delete(Role),
                        ok
                      end
            }
        ,#gm_cmd{
            cmd = "增加情人节活动积分"
            ,args = [
                {int, "score", 1}
            ]
            ,do = fun([Score], Role) ->
                holiday_valentines_mgr:gm_add_score(Role, Score),
                ok
                  end
        }
        ,#gm_cmd{
            cmd = "合服目标奖励清空"
            ,args = []
            ,do = fun([], Role) ->
                    NewRole = holiday_merge_goal_mgr:gm_delete_reward(Role),
                    {ok, NewRole}
                  end
        }
        ,#gm_cmd{
            cmd = "组队竞技场下阶段"
            ,args = []
            ,do = fun([], Role) ->
                    cluster_dynamic_group:group_cast(1, arena_team_mgr, m, []),
                    ok
                  end
        }
        ,#gm_cmd{
            cmd = "组队竞技场加挑战次数"
            ,args = [{int, "Count", 10}]
            ,do = fun([Count], Role) ->
                    arena_team_lib:gm_add_count(Role, Count),
                    ok
                  end
        }
        ,#gm_cmd{
            cmd = "合服目标全清"
            ,args = []
            ,do = fun([], Role) ->
                holiday_merge_goal_mgr:gm_delete_all(Role),
                ok
                  end
        }
        ,#gm_cmd{
            cmd = "圣夜奇境排行榜全清"
            ,args = []
            ,do = fun([], Role) ->
                monopoly_dungeons_guild_rank:gm_delete(),
                ok
                  end
        }
        ,#gm_cmd{
            cmd = "加探索度"
            ,args = [
            {int, "stage", 1}
             ,{int, "develop", 100}
            ]
            ,do = fun([StageId, Develop], Role) ->
                   NewRole = monopoly_maps:gm_add_develop(StageId, Develop, Role),
                     {ok, NewRole}
                  end
        }
        ,#gm_cmd{
            cmd = "挑战Boss刷新"
            ,args = []
            ,do = fun([], #role{guild_bag = #guild_bag{id = Gid}}) ->
                   monopoly_dungeons:info(Gid, gm_update),
                    ok
                  end
        }
        ,#gm_cmd{
            cmd = "Boss死亡"
            ,args = [
                {int, "stage", 1}
                ,{int, "boss_id", 1}
                ,{int, "dsp", 1}
            ]
            ,do = fun([StageId, BossId, Dps], Role) ->
                monopoly_dungeons:gm_kill(StageId, BossId, Dps, Role),
                ok
                  end
        }
        ,#gm_cmd{
            cmd = "新手训练营清空"
            ,args = []
            ,do = fun([], Role) ->
                NewRole = training_camp:gm_clean(Role),
                 {ok, NewRole}
                  end
        }
        ,#gm_cmd{
            cmd = "七日目标重置"
            ,args = []
            ,do = fun([], Role) ->
                NewRole = day_goals:gm_reset(Role),
                {ok, NewRole}
                  end
        }
        ,#gm_cmd{
            cmd = "召唤设置"
            ,args = [
                {int, "库", 300},
                {int, "抽奖次数", 1900},
                {int, "上次出5星次数", 1860}
            ]
            ,do = fun([GroupId, DrawTimes, LastHitFiveStar], Role) ->
                recruit:gm_set_time(Role, GroupId, DrawTimes, LastHitFiveStar)
             end
        }
        ,#gm_cmd{
            cmd = "巅峰冠军赛初始参赛人员"
            ,args = [
            ]
            ,do = fun([], Role) ->
                arena_peak_champion_mgr:info(gm_re_ready),
                ok
             end
        }
        ,#gm_cmd{
            cmd = "巅峰冠军赛开启"
            ,args = [
            ]
            ,do = fun([], Role) ->
                arena_peak_champion_mgr:info(open),
                ok
             end
        }
        ,#gm_cmd{
            cmd = "巅峰冠军赛重置红点"
            ,args = [
            ]
            ,do = fun([], Role) ->
                NewRole = arena_peak_champion:reset_point2(Role),
                {ok, NewRole}
             end
        }
        ,#gm_cmd{
            cmd = "巅峰冠军赛下阶段"
            ,args = [
            ]
            ,do = fun([], Role) ->
                case arena_peak_champion:check_open(Role) of
                    false -> ok;
                    _ ->
                        case arena_peak_champion:get_main_id(Role) of
                            undefined -> ok;
                            Sid ->
                                cluster_lib:cast(Sid, arena_peak_champion_mgr, m, []),
                                ok
                        end
                end,
                ok
             end
        }
        ,#gm_cmd{
            cmd = "位面守卫匹配上报"
            ,args = [
            ]
            ,do = fun([], Role) ->
                        formation_role_lib:login(Role#role{m_var = #m_var{}}),
                        ok
                  end
        }
        ,#gm_cmd{
            cmd = "位面守卫匹配"
            ,args = [
                {int, "次数", 1}
                ,{term, "战力列表", []}
            ]
            ,do = fun([N, Powers], Role) ->
                     formation_role_lib:test_match(Role, {N, Powers})
                  end
        }
        ,#gm_cmd{
            cmd = "位面重置"
            ,args = []
            ,do = fun([], Role) ->
                {ok, secret_dun:gm_reset(Role)}
                  end
        }
        ,#gm_cmd{
            cmd = "位面通关"
            ,args = [
            {int, "id", 1}
        ]
            ,do = fun([Id], Role) ->
                {ok, secret_dun:gm_pass(Role, Id)}
                  end
        }
        ,#gm_cmd{
            cmd = "位面指定副本"
            ,args = [
                {int, "id", 999}
            ]
            ,do = fun([Id], Role) ->
                secret_dun:gm_dun(Role, Id)
                  end
        }
%%        ,#gm_cmd{
%%            cmd = "位面指定遗物"
%%            ,args = [
%%                {int, "id", 10001}
%%            ]
%%            ,do = fun([Id], Role) ->
%%                secret_dun:gm_buff(Role, Id)
%%                  end
%%        }
        ,#gm_cmd{
            cmd = "提交贡品"
            ,args = [
                {int, "num", 1}
            ]
            ,do = fun([Num], _Role) ->
                holiday_nian_mgr:gm_commit_tribute(Num),
                ok
                  end
        }
        ,#gm_cmd{
            cmd = "年兽操盘"
            ,args = [
                {int, "type", 1}
            ]
            ,do = fun([Type], _Role) ->
                holiday_nian_mgr:gm_operation(Type),
                ok
                  end
        }
        ,#gm_cmd{
            cmd = "年兽重置"
            ,args = []
            ,do = fun([], Role) ->
            {ok, holiday_nian:gm_reset(Role)}
                  end
        }
        ,#gm_cmd{
            cmd = "年兽管理器重置"
            ,args = []
            ,do = fun([], _Role) ->
                holiday_nian_mgr:gm_reset(),
                ok
                  end
        }
        ,#gm_cmd{
            cmd = "年兽挑战次数"
            ,args = []
            ,do = fun([], Role) ->
                 {ok, holiday_nian:gm_reset_time(Role)}
                  end
        }
        ,#gm_cmd{
            cmd = "位面重置2"
            ,args = []
            ,do = fun([], Role) ->
                {ok, planes:gm_reset(Role)}
                  end
        }
        ,#gm_cmd{
            cmd = "位面重置3"
            ,args = []
            ,do = fun([], Role) ->
                {ok, planes:gm_reset1(Role)}
                  end
        }
        ,#gm_cmd{
            cmd = "位面雇佣机器人"
            ,args = [
                {int, "id"}
            ]
            ,do = fun([Id], Role) ->
                planes:gm_robot(Role, Id)
                  end
        }
        ,#gm_cmd{
            cmd = "位面指定遗物"
            ,args = [
                {int, "id", 10001}
            ]
            ,do = fun([Id], Role) ->
                planes:gm_buff(Role, Id)
                  end
        }
        ,#gm_cmd{
            cmd = "位面匹配"
            ,args = []
            ,do = fun([], Role) ->
                partner_rand_lib:gm_match(Role)
                  end
        }
        ,#gm_cmd{
            cmd = "订阅特权"
            ,args = [
                {int, "id", 1}
            ]
            ,do = fun([Id], Role) ->
                subscriber:gm_buy(Role, Id)
                  end
        }
        ,#gm_cmd{
            cmd = "订阅特权过期"
            ,args = []
            ,do = fun([], Role) ->
                subscriber:gm_reset(Role)
                  end
        }
        ,#gm_cmd{
            cmd = "查看神装战力"
            ,args = []
            ,do = fun([], Role) ->
                holy_eqm_lottery:gm_look_power(Role),
                ok
                  end
        }
        ,#gm_cmd{
            cmd = "女神次数"
            ,args = []
            ,do = fun([], Role) ->
              holiday_valentine_boss:reset_time(Role)
                  end
        }
        ,#gm_cmd{
            cmd = "符文重铸测试"
            ,args = [
                {int, "是否幸运重铸", 0},
                {int, "符文id", 10455},
                {int, "测试次数", 10}
            ]
            ,do = fun([IsLucky, ItemId, Times], Role) ->
                case  partner_artifact:gm_test_refresh(Role, IsLucky, ItemId, Times, {[], 0, 0}) of
                    {false, Msg} ->
                        {reply, Msg};
                    {NRole, {BidLT, Count, Count2}} ->
                        BidL = lists:keysort(1, BidLT),
                        BidSum = lists:sum([Num1 || {_, _, Num1} <- BidL]),
                        Fun = fun({Bid, SkillName, Num3}, {AccMsg, Acc}) ->
                            Msg = util:fbin(?T("id：~w: 技能名:~ts  数量:~w  比率:~w% \n"), [Bid, SkillName, Num3, util:round(Num3/Acc * 1000)/10]),
                            {<<AccMsg/binary, Msg/binary>>, Acc}
                              end,
                        {PtnMsg1, _} = lists:foldl(Fun, {<<>>, BidSum}, BidL),
                        Msg1 = util:fbin(?T("双高技能比率:~w \n 极品双高技能比率:~w \n"), [util:round(Count/Times * 1000)/10, util:round(Count2/Times * 1000)/10]),
                        PtnMsg = <<Msg1/binary, "技能ID比率:\n"/utf8, PtnMsg1/binary>>,
                        {reply, util:fbin(?T("~ts"), [PtnMsg]), NRole}
                end
                  end
        }
        ,#gm_cmd{
            cmd = "冠军赛查看机器人伙伴星级数据"
            ,args = []
            ,do = fun([], Role) ->
                        BidLT = arena_champion_mgr:gm_get_all_robot_star(),
                        BidL = lists:keysort(1, BidLT),
                        Fun = fun({Bid, Num3}, {AccMsg, Acc}) ->
                            Msg = util:fbin(?T("星级：~w: 数量:~w \n"), [Bid, Num3]),
                            {<<AccMsg/binary, Msg/binary>>, Acc}
                              end,
                        {PtnMsg1, _} = lists:foldl(Fun, {<<>>, []}, BidL),
                        PtnMsg = <<"机器人伙伴信息:\n"/utf8, PtnMsg1/binary>>,
                        {reply, util:fbin(?T("~ts"), [PtnMsg]), Role}
                end
        }
        ,#gm_cmd{
            cmd = "周冠军赛查看机器人伙伴星级数据"
            ,args = []
            ,do = fun([], Role) ->
                        BidLT = arena_cluster_champion_mgr:gm_get_all_robot_star(),
                        BidL = lists:keysort(1, BidLT),
                        Fun = fun({Bid, Num3}, {AccMsg, Acc}) ->
                            Msg = util:fbin(?T("星级：~w: 数量:~w \n"), [Bid, Num3]),
                            {<<AccMsg/binary, Msg/binary>>, Acc}
                              end,
                        {PtnMsg1, _} = lists:foldl(Fun, {<<>>, []}, BidL),
                        PtnMsg = <<"机器人伙伴信息:\n"/utf8, PtnMsg1/binary>>,
                        {reply, util:fbin(?T("~ts"), [PtnMsg]), Role}
                  end
            }
            ,#gm_cmd{
                cmd = "位面输出"
                ,args = [
                    {int, "行数", 1},
                    {int, "格子", 1}
                ]
                ,do = fun([Line, Index], Role) ->
                    planes:gm_info(Role, Line, Index),
                    ok
                      end
            }
        ,#gm_cmd{
            cmd = "清空排行榜"
            ,args = [
                {int, "类型", 0}
            ]
            ,do = fun([Type], _Role) ->
                 rank_mgr:clear(Type),
                ok
                  end
        }
        ,#gm_cmd{
        cmd = "竞技场清空排行榜"
        ,args = []
        ,do = fun([], _Role) ->
                arena_mgr:gm_delete_rank(),
            ok
              end
    }
        ,#gm_cmd{
            cmd = "冠军赛同步数据"
            ,args = []
            ,do = fun([], _Role) ->
            arena_peak_champion_mgr:gm_update(),
                ok
                  end
        }
        ,#gm_cmd{
            cmd = "阵容上报"
            ,args = []
            ,do = fun([], Role) ->
            formation_role_lib:gm_info(Role),
                ok
                  end
        }
        ,#gm_cmd{
            cmd = "阵容上报2"
            ,args = []
            ,do = fun([], Role) ->
                formation_role_lib:gm_info_test(Role),
                ok
                  end
        }
        ,#gm_cmd{
            cmd = "活动组队竞技加次数"
            ,args = []
            ,do = fun([], Role = #role{id = RoleId}) ->
            var:set_role_var(RoleId, day, ?var_role_day_var_holiday_arena_team_count, 20),
            ok
                  end
        }
        ,#gm_cmd{
            cmd = "活动组队竞技下阶段"
            ,args = []
            ,do = fun([], Role = #role{id = RoleId}) ->
                cluster_lib:cast(center, c_holiday_arena_team_mgr, m, []),
                ok
            end
        }
        ,#gm_cmd{
            cmd = "活动组队竞技重置赛季"
            ,args = []
            ,do = fun([], Role = #role{id = RoleId}) ->
                cluster_lib:cast(center, c_holiday_arena_team_mgr, gm_clear, []),
                notice:alert(?T("当前处于数据采集期，5分钟后再敲活动组队竞技下阶段")),
                ok
            end
        }
        ,#gm_cmd{
            cmd = "活动组队竞技查看标准战力"
            ,args = []
            ,do = fun([], Role = #role{id = RoleId}) ->
                BasePower = holiday_arena_team_lib:gm_get_base_power(Role),
                {reply, util:fbin(?T("标准战力为：~w"), [BasePower])}
                  end
        }
        ,#gm_cmd{
            cmd = "公会技能突破"
            ,args = []
            ,do = fun([], Role ) ->
                NewRole = guild_skill:gm_break(Role),
                {ok, NewRole}
                  end
        }
        ,#gm_cmd{
            cmd = "公会突破技能"
            ,args = [
            {int, "职业", 2}
            ,{int, "属性1等级", 1}
            ,{int, "属性2等级", 1}
            ,{int, "属性3等级", 1}
            ,{int, "属性4等级", 1}
            ,{int, "技能等级", 1}
        ]
            ,do = fun([Type, Lev1, Lev2, Lev3, Lev4, SkillLev], Role) ->
                NewRole = guild_skill:gm_set_break(Role, {Type, Lev1, Lev2, Lev3, Lev4, SkillLev}),
                {ok, NewRole}
                  end
        }
        ,#gm_cmd{
            cmd = "查看公会突破技能"
            ,args = [
                {int, "职业", 2}
            ]
            ,do = fun([Type], Role) ->
                guild_skill:gm_info_break(Role, Type),
                ok
                  end
        }
        ,#gm_cmd{
            cmd = "新服演武重置次数"
            ,args = []
            ,do = fun([], Role) ->
                NewRole = holiday_practise_tower_lib:gm_reset_time(Role),
                {ok, NewRole}
                  end
        }
            ,#gm_cmd{
            cmd = "新服演武层数"
            ,args = [
                {int, "层数", 1}
            ]
            ,do = fun([Id], Role) ->
                NewRole = holiday_practise_tower_lib:gm_set_id(Role, Id),
                {ok, NewRole}
                  end
        }
    ].

%% @doc 执行命令
-spec do(string(), #role{}) -> {reply, string()} | {reply, string(), #role{}}.
do(CmdStr, Role) when is_binary(CmdStr) ->
    do(string:tokens(unicode:characters_to_list(CmdStr), "\n"), Role);
do([CmdStr | T], Role) when is_list(CmdStr) ->
    case do(CmdStr, Role) of
        Ret when T =:= [] -> Ret;
        {ok, NRole} -> do(T, NRole);
        {reply, _, NRole} -> do(T, NRole);
        _ -> do(T, Role)
    end;
do(CmdStr, Role) ->
    case string:tokens(CmdStr, " ") of
        [] -> {reply, {<<"忽略"/utf8>>}};
        [Cmd | A] ->
            case lists:keyfind(Cmd, #gm_cmd.cmd, cmds()) of
                false ->
                    ?ERR("不支持的命令:~ts", [CmdStr]),
                    {reply, {<<"不支持的命令"/utf8>>}};
                GmCmd = #gm_cmd{do = Do, args = ArgDefine} ->
                    case parse_args(ArgDefine, A, []) of
                        {error, Reason} ->
                            ?ERR("解析参数出错:~p  ~ts", [CmdStr, Reason]),
                            {reply, {util:fbin("命令[~ts]执行失败: ~ts~n命令说明:~ts~n", [Cmd, Reason, help([GmCmd])])}};
                        {ok, Args} ->
                            case catch Do(Args, Role) of
                                ok -> ok;
                                {ok, NewRole} -> {ok, NewRole};
                                {false, Msg} -> {reply, {util:fbin("[SRV] ~ts", [Msg])}};
                                {error, Msg} -> {reply, {util:fbin("[SRV] ~ts", [Msg])}};
                                {reply, Msg} -> {reply, {util:fbin("[SRV] ~ts", [Msg])}};
                                {reply, Msg, NewRole} -> {reply, {util:fbin("[SRV] ~ts", [Msg])}, NewRole};
                                Err ->
                                    ?ERR("命令[~ts]执行失败: ~w", [Cmd, Err]),
                                    {reply, {util:fbin("[SRV]命令[~ts]执行失败~n", [Cmd])}}
                            end
                    end
            end
    end.

%% 执行命令组
do_cmds([], Role) ->
    {ok, Role};
do_cmds([{Cmd, Args} | T], Role) ->
    case lists:keyfind(Cmd, #gm_cmd.cmd, cmds()) of
        false ->
            sys_conn:pack_send(9900, {util:fbin(?T("不支持的命令: ~ts"), [Cmd])}),
            do_cmds(T, Role);
        #gm_cmd{do = Do} ->
            case catch Do(Args, Role) of
                ok -> do_cmds(T, Role);
                {ok, NewRole} -> do_cmds(T, NewRole);
                {reply, Msg, NewRole} ->
                    sys_conn:pack_send(9900, {util:fbin("<SRV> ~ts", [Msg])}),
                    do_cmds(T, NewRole);
                Err ->
                    ?ERR("命令[~ts]执行失败: ~w", [Cmd, Err]),
                    do_cmds(T, Role)
            end
    end.

%% 解析参数
parse_args([], _, L) -> {ok, lists:reverse(L)};
parse_args([{_Type, _Desc, DefVal} | T], [], L) -> %% 带默认值处理
    parse_args(T, [], [DefVal | L]);
parse_args(_, [], _L) -> {error, "参数不完整"};
parse_args([{Type, Desc, _} | T], Args, L) ->
    parse_args([{Type, Desc} | T], Args, L);
parse_args([{term, Desc} | T], [V | Args], L) ->
    case catch util:string_to_term(V) of
        {ok, A} ->
            parse_args(T, Args, [A | L]);
        _ ->
            {error, util:cn("参数[~ts]无法转换成term", [Desc])}
    end;
parse_args([{int, Desc} | T], [V | Args], L) ->
    case catch list_to_integer(V) of
        {'EXIT', _} ->
            {error, util:cn("参数[~ts]无法转换成int", [Desc])};
        A ->
            parse_args(T, Args, [A | L])
    end;
parse_args([{atom, _Desc} | T], [V | Args], L) ->
    parse_args(T, Args, [list_to_atom(V) | L]);
parse_args([{float, Desc} | T], [V | Args], L) ->
    case catch list_to_float(V) of
        {'EXIT', _} ->
            {error, util:cn("参数[~ts]无法转换成float", [Desc])};
        A ->
            parse_args(T, Args, [A | L])
    end;
parse_args([{bin, Desc} | T], [V | Args], L) ->
    case catch unicode:characters_to_binary(V) of
        {'EXIT', _} ->
            {error, util:cn("参数[~ts]无法转换成bitstring", [Desc])};
        A ->
            parse_args(T, Args, [A | L])
    end;
parse_args([{_, _} | T], [V | Args], L) ->
    parse_args(T, Args, [V | L]).

%%----------------------------------------------------
%% 私有函数
%%----------------------------------------------------

%% 生成帮助信息
help(Cmds) -> unicode:characters_to_binary(lists:concat(lists:reverse(do_help(Cmds, [])))).
do_help([], L) -> L;
do_help([#gm_cmd{cmd = Cmd, args = Args, desc = Desc} | T], L) ->
    S = lists:concat(["> 说明：", Desc, ":\n  GM命令：", Cmd, lists:concat([" [" ++ to_help_args(A) ++ "]" || A <- Args]), "\n"]),
    do_help(T, [S | L]).
to_help_args({_, Desc}) ->
    lists:concat([Desc, ",必须项"]);
to_help_args({_, Desc, DefVal}) ->
    lists:concat([Desc, ",默认值(", util:to_list(DefVal),")"]).

clone_account(Account, Role = #role{sex = Sex, career = Career, channel = Channel}) ->
    SrvId = sys_env:get(server_id),
    case db:get_one("SELECT count(*) FROM role WHERE account = binary ? ", [Account]) of
        {error, _} -> {reply, "系统繁忙"};
        {ok, Num} when Num >= 1 -> {reply, "账号已存在"};
        {ok, _} ->
            Rid = sys_env:update_counter(role_max_rid, 1),
            Name = role_misc:rand_name(Rid),
            IpBin = <<"0.0.0.0">>,
            Now = date:unixtime(),
            Sql =
                "insert into role("
                "rid, srv_id, account, name, sex, career "
                ", lev, reg_time, login_time, logout_time "
                ", reg_ip, login_ip, is_online, getui_cid, device_type, os_ver, carrier_name, net_type"
                ", reg_channel, reg_device_id, reg_idfa, reg_os_name, reg_app_name, reg_package_name, reg_package_version"
                ", channel, device_id, idfa, os_name, app_name, package_name, package_version, acc_group"
                ") values ("
                "?, ?, ?, ?, ?, ?"
                ", ?, ?, ?, ?"
                ", ?, ?, ?, ?, ?, ?, ?, ?"
                ", ?, ?, ?, ?, ?, ?, ?"
                ", ?, ?, ?, ?, ?, ?, ?, ?"
                ")",
            Agrs = [
                Rid, SrvId, Account, Name, Sex, Career
                , 1, Now, 0, 0
                , IpBin, IpBin, 0, Role#role.getui_cid, Role#role.device_type, Role#role.os_ver, Role#role.carrier_name, Role#role.net_type
                , Channel, Role#role.device_id, Role#role.idfa, Role#role.os_name, Role#role.app_name, Role#role.package_name, Role#role.package_ver
                , Channel, Role#role.device_id, Role#role.idfa, Role#role.os_name, Role#role.app_name, Role#role.package_name, Role#role.package_ver, <<"2">>
            ],
            case db:insert(Sql, Agrs) of
                {error, _} -> {reply, "系统繁忙"};
                _ ->
                    NRole = Role#role{id = {Rid, SrvId}, account = Account, name = Name, pid = undefined},
                    role_data:local_save(to_db, NRole),
                    {reply, "克隆成功"}
            end
    end.
