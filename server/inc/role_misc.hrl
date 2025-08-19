%%----------------------------------------------------
% 角色杂项数据 不持久化处理
%% @author whjing2011@gmail.com
%%----------------------------------------------------

% 角色杂项数据 不持久化处理
-record(role_misc, {
    reg_zero_time = 0       %% 角色注册时间
    ,self_charge = 0        %% 角色自充值状态
    ,combat_watch_pid = 0   %% 观战PID
    ,mail_posting = []      %% 邮件投递
    ,is_do_online = 0       %% 是否执行了role_logout:set_online/set_offline操作
    ,gm_attr = []           %% GM属性值
    ,dun_auto_num = 0       %% 副本自动通关次数
    ,dun_auto_lose = 0      %% 副本自动通关失败次数
    ,invite_code_list = []  %% 邀请绑定列表
    ,return_code_list = []  %% 回归绑定列表
    ,need_captcha = 0       %% 验证码验证
}).
    
